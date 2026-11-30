import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/data_source.dart';
import 'package:PiliPlus/plugin/pl_player/models/play_status.dart';
import 'package:synchronized/synchronized.dart';

class WindowPlayback {
  WindowPlayback({required this.currentPlayer, required this.pauseOnMinimize});

  final PlPlayerController? Function() currentPlayer;
  final bool Function() pauseOnMinimize;
  final _lock = Lock();
  bool _minimized = false;
  bool _inTray = false;
  bool _disposed = false;
  PlPlayerController? _pausedPlayer;
  DataSource? _pausedSource;

  Future<void> update({bool? minimized, bool? inTray}) {
    final wasHidden = _minimized || _inTray;
    _minimized = minimized ?? _minimized;
    _inTray = inTray ?? _inTray;
    final hidden = _minimized || _inTray;
    if (hidden == wasHidden) return Future.value();

    // A quick restore must wait for the preceding player.pause() to finish.
    return _lock.synchronized(() async {
      final pausedPlayer = _pausedPlayer;
      final pausedSource = _pausedSource;
      _forgetPausedPlayer();
      if (_disposed || !pauseOnMinimize()) return;
      final player = currentPlayer();
      if (player == null || player.videoPlayerController == null) return;
      if (hidden) {
        if (!player.playerStatus.isPlaying) return;
        final source = player.dataSource;
        await player.pause();
        if (_disposed ||
            currentPlayer() != player ||
            player.dataSource != source ||
            !player.playerStatus.isPaused) {
          return;
        }
        _pausedPlayer = player;
        _pausedSource = source;
        player.addStatusLister(_onStatus);
      } else if (pausedPlayer == player &&
          pausedSource == player.dataSource &&
          player.playerStatus.isPaused) {
        await player.play();
      }
    });
  }

  void _onStatus(PlayerStatus status) {
    if (!status.isPaused) _pausedSource = null;
  }

  void _forgetPausedPlayer() {
    _pausedPlayer?.removeStatusLister(_onStatus);
    _pausedPlayer = null;
    _pausedSource = null;
  }

  void dispose() {
    _disposed = true;
    _forgetPausedPlayer();
  }
}
