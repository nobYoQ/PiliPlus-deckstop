import 'dart:async';

import 'package:PiliPlus/pages/video/widgets/player_focus.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart';

class _Player extends Fake implements Player {}

class _Controller extends Fake implements PlPlayerController {
  @override
  final videoPlayerController = _Player();
  @override
  final isLive = false;
  @override
  final maxVolume = 5.0;
  @override
  final volume = 1.0.obs;
  @override
  final longPressStatus = false.obs;
  @override
  Timer? longPressTimer;
  @override
  void cancelLongPressTimer() {
    longPressTimer?.cancel();
    longPressTimer = null;
  }

  @override
  Future<void> setVolume(double value, {bool showIndicator = true}) async {
    volume.value = value;
  }

  @override
  Future<void> setLongPressStatus(bool value) async {
    longPressStatus.value = value;
  }
}

void main() {
  testWidgets('切窗后停止重复调音，回到播放器仍可重新按键', (tester) async {
    final player = _Controller();
    await tester.pumpWidget(
      PlayerFocus(
        plPlayerController: player,
        onSendDanmaku: () {},
        child: const SizedBox(),
      ),
    );
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump(const Duration(milliseconds: 150));
    final beforeBlur = player.volume.value;
    expect(beforeBlur, closeTo(1.2, 0.001));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 1));
    expect(player.volume.value, beforeBlur);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(player.volume.value, closeTo(1.1, 0.001));
  });

  testWidgets('移出播放器焦点会退出长按倍速，迟到的松键不会快进', (tester) async {
    final player = _Controller();
    final other = FocusNode();
    addTearDown(other.dispose);
    await tester.pumpWidget(
      Column(
        children: [
          PlayerFocus(
            plPlayerController: player,
            onSendDanmaku: () {},
            child: const SizedBox(),
          ),
          Focus(focusNode: other, child: const SizedBox()),
        ],
      ),
    );
    await tester.pump();
    final playerFocus = FocusManager.instance.primaryFocus!;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(const Duration(milliseconds: 250));
    expect(player.longPressStatus.value, isTrue);
    other.requestFocus();
    await tester.pump();
    expect(player.longPressStatus.value, isFalse);
    playerFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    expect(tester.takeException(), isNull);
  });
}
