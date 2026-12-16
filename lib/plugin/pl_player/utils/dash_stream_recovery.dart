import 'dart:convert' show jsonDecode;

import 'package:media_kit/media_kit.dart';

/// Windows 点播的两条 DASH 流共用播放时钟。一条流提前结束时，
/// 另一条仍能推动进度，mpv 也不会报告 buffering。
class DashStreamRecovery {
  DashStreamRecovery({this.onReloaded});

  final void Function()? onReloaded;
  static const _tolerance = Duration(seconds: 2);
  bool _waitingForBuffer = false;
  bool _reloading = false;

  Future<void> check(Player player) async {
    if (_reloading || player.current.length != 1 || !_shouldReload(player)) {
      return;
    }
    _reloading = _waitingForBuffer = true;
    try {
      // seek 可能再次命中已截断的缓存。替换当前媒体可保留暂停状态及倍速。
      final media = player.current.single.copyWith(
        start: player.state.position,
      );
      await player.replaceSingle(media);
      if (identical(player.current.singleOrNull, media)) onReloaded?.call();
    } finally {
      _reloading = false;
    }
  }

  bool _shouldReload(Player player) {
    final state = player.state;
    final position = state.position;
    if (!state.playing ||
        state.completed ||
        state.buffering ||
        state.buffer <= Duration.zero ||
        state.duration - position <= _tolerance) {
      return false;
    }

    // 重开后先等缓冲重新追上播放位置，避免对同一次断流循环重试。
    if (state.buffer > position) _waitingForBuffer = false;
    if (_waitingForBuffer || position - state.buffer < _tolerance) {
      return false;
    }

    // 只有总缓冲落后时才跨 FFI 查询各轨，排除普通缓冲和跳转时的旧值。
    final cache = player.getProperty('demuxer-cache-state');
    if (cache.isEmpty) return false;
    try {
      if (jsonDecode(cache) case {'ts-per-stream': final List streams}) {
        final seconds =
            position.inMicroseconds / Duration.microsecondsPerSecond;
        String? exhausted;
        String? active;
        for (final stream in streams) {
          if (stream
              case {
                'type': final String type,
                'cache-end': final num end,
                'cache-duration': final num remaining,
                'reader-pts': final num reader,
              }
              when type == 'video' || type == 'audio') {
            if (remaining == 0 && seconds - end >= _tolerance.inSeconds) {
              exhausted = type;
            } else if (end >= seconds && reader >= seconds - 0.5) {
              active = type;
            }
          }
        }
        return exhausted != null && active != null && exhausted != active;
      }
    } on FormatException {
      // 部分 libmpv 版本没有可解析的分轨缓存信息。
    }
    return false;
  }
}
