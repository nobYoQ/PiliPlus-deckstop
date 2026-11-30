import 'dart:async';

import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_source.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:PiliPlus/utils/desktop/window_playback.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';

class _Player extends Fake implements Player {}

class _Controller extends Fake implements PlPlayerController {
  @override
  final videoPlayerController = _Player();
  @override
  DataSource dataSource = NetworkSource(
    videoSource: 'first',
    audioSource: null,
  );
  @override
  PlayerStatus playerStatus = .playing;
  final calls = <String>[];
  final listeners = <ValueChanged<PlayerStatus>>{};
  Completer<void>? pendingPause;

  @override
  void addStatusLister(ValueChanged<PlayerStatus> listener) =>
      listeners.add(listener);
  @override
  void removeStatusLister(ValueChanged<PlayerStatus> listener) =>
      listeners.remove(listener);
  @override
  Future<void> pause({bool notify = true, bool isInterrupt = false}) async {
    calls.add('pause');
    await pendingPause?.future;
    changeStatus(.paused);
  }

  @override
  Future<void> play({bool repeat = false, bool hideControls = true}) async {
    calls.add('play');
    changeStatus(.playing);
  }

  void changeStatus(PlayerStatus status) {
    playerStatus = status;
    for (final listener in listeners) {
      listener(status);
    }
  }
}

void main() {
  late _Controller player;
  late bool enabled;
  late WindowPlayback playback;
  setUp(() {
    enabled = true;
    player = _Controller();
    playback = WindowPlayback(
      currentPlayer: () => player,
      pauseOnMinimize: () => enabled,
    );
  });
  tearDown(() => playback.dispose());

  test('快速还原等待暂停完成，重复窗口事件只恢复一次', () async {
    player.pendingPause = Completer<void>();
    final minimize = playback.update(minimized: true);
    final restore = playback.update(minimized: false);
    await playback.update(minimized: false);
    expect(player.calls, ['pause']);
    player.pendingPause!.complete();
    await Future.wait([minimize, restore]);
    expect(player.calls, ['pause', 'play']);
  });

  test('隐藏到托盘与最小化重叠时，只在窗口重新可见后播放', () async {
    await playback.update(inTray: true);
    await playback.update(minimized: true);
    await playback.update(inTray: false);
    expect(player.calls, ['pause']);
    await playback.update(minimized: false);
    expect(player.calls, ['pause', 'play']);
  });

  test('原本暂停、禁用设置或还原前关闭设置时不启动播放', () async {
    player.playerStatus = .paused;
    await playback.update(minimized: true);
    await playback.update(minimized: false);
    player.playerStatus = .playing;
    enabled = false;
    await playback.update(minimized: true);
    await playback.update(minimized: false);
    expect(player.calls, isEmpty);
    enabled = true;
    await playback.update(minimized: true);
    enabled = false;
    await playback.update(minimized: false);
    expect(player.calls, ['pause']);
  });

  test('切换媒体、播放器或在后台重新播放再手动暂停时不恢复', () async {
    await playback.update(minimized: true);
    player.dataSource = NetworkSource(videoSource: 'second', audioSource: null);
    await playback.update(minimized: false);
    expect(player.calls, ['pause']);
    player.playerStatus = .playing;
    await playback.update(minimized: true);
    player
      ..changeStatus(.playing)
      ..changeStatus(.paused);
    await playback.update(minimized: false);
    expect(player.calls, ['pause', 'pause']);
    player.playerStatus = .playing;
    await playback.update(minimized: true);
    final previous = player;
    player = _Controller()..playerStatus = .paused;
    await playback.update(minimized: false);
    expect(player.calls, isEmpty);
    expect(previous.listeners, isEmpty);
  });
}
