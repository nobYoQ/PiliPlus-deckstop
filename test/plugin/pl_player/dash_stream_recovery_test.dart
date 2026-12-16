import 'dart:async';
import 'dart:convert';

import 'package:PiliPlus/plugin/pl_player/utils/dash_stream_recovery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';

const _media = Media('edl://test', extras: {'cache': 'yes'});
const _video = {
  'type': 'video',
  'cache-end': 2.268933,
  'reader-pts': 2.268933,
  'cache-duration': 0,
};
const _audio = {
  'type': 'audio',
  'cache-end': 45.397333,
  'reader-pts': 4.352,
  'cache-duration': 41.045333,
};

class _Player extends Fake implements Player {
  @override
  final current = [_media];
  @override
  final state = PlayerState(
    playing: true,
    position: const Duration(milliseconds: 4300),
    buffer: const Duration(microseconds: 2268933),
    duration: const Duration(minutes: 3),
  );
  String cache = jsonEncode({
    'ts-per-stream': [_video, _audio],
  });
  int reads = 0;
  int reloads = 0;
  Completer<void>? pending;

  @override
  String getProperty(String property) {
    expect(property, 'demuxer-cache-state');
    reads++;
    return cache;
  }

  @override
  Future<void> replaceSingle(Media media, {bool synchronized = true}) async {
    reloads++;
    current[0] = media;
    await pending?.future;
  }
}

void main() {
  late _Player player;
  late DashStreamRecovery recovery;
  late int restored;
  setUp(() {
    player = _Player();
    restored = 0;
    recovery = DashStreamRecovery(onReloaded: () => restored++);
  });

  test('暂停期间视频断流，恢复播放后按音频当前进度重开并保留选项', () async {
    player.state.playing = false;
    await recovery.check(player);
    expect(player.reads, 0);
    player.state.playing = true;
    await recovery.check(player);
    expect(player.reloads, 1);
    expect(player.current.single.uri, _media.uri);
    expect(player.current.single.extras, _media.extras);
    expect(player.current.single.start, player.state.position);
    expect(restored, 1);
  });

  test('音轨提前耗尽时同样恢复，不依赖音视频轨道顺序', () async {
    player.cache = jsonEncode({
      'ts-per-stream': [
        {..._video, 'type': 'audio'},
        {..._audio, 'type': 'video'},
      ],
    });
    await recovery.check(player);
    expect(player.reloads, 1);
  });

  test('正常缓存、短暂落后、缓冲中、片尾和播完时不查询分轨状态', () async {
    for (final ms in [0, 12000, 3000]) {
      player.state.buffer = Duration(milliseconds: ms);
      await recovery.check(player);
    }
    player.state
      ..buffer = const Duration(seconds: 2)
      ..buffering = true;
    await recovery.check(player);
    player.state
      ..buffering = false
      ..completed = true;
    await recovery.check(player);
    player.state
      ..completed = false
      ..duration = const Duration(seconds: 6);
    await recovery.check(player);
    expect(player.reads, 0);
  });

  test('无法确认单轨耗尽时不重开，包括跳转后的旧缓存和字幕轨', () async {
    for (final streams in [
      [_video],
      [
        _video,
        {..._video, 'type': 'audio'},
      ],
      [
        _video,
        {..._audio, 'reader-pts': 1},
      ],
      [
        _audio,
        {..._audio, 'type': 'video'},
      ],
      [
        _audio,
        {..._video, 'type': 'sub'},
      ],
      [
        _audio,
        {..._video, 'cache-duration': 0.5},
      ],
    ]) {
      player.cache = jsonEncode({'ts-per-stream': streams});
      await recovery.check(player);
    }
    for (final invalid in ['', 'unavailable', '{}', '{"ts-per-stream":[{}]}']) {
      player.cache = invalid;
      await recovery.check(player);
    }
    expect(player.reloads, 0);
  });

  test('只重开一次，缓存恢复后才处理下一次独立断流', () async {
    player.pending = Completer<void>();
    final first = recovery.check(player);
    await recovery.check(player);
    player.pending!.complete();
    await first;
    await recovery.check(player);
    expect(player.reloads, 1);
    player.state.buffer = const Duration(seconds: 9);
    await recovery.check(player);
    player.state.buffer = const Duration(microseconds: 2268933);
    await recovery.check(player);
    expect(player.reloads, 2);
  });

  test('重开期间已切换媒体，不给新视频挂载旧字幕', () async {
    player.pending = Completer<void>();
    final pending = recovery.check(player);
    player.current[0] = _media;
    player.pending!.complete();
    await pending;
    expect(restored, 0);
  });
}
