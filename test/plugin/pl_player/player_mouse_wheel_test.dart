import 'dart:io' show Platform;

import 'package:PiliPlus/common/widgets/gesture/mouse_interactive_viewer.dart';
import 'package:PiliPlus/common/widgets/gesture/player_mouse_wheel.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('切屏后即使 Flutter 仍记录 Alt 按下，画面和控制条上的滚轮都能调音量', (
    tester,
  ) async {
    final deltas = <double>[];
    final transform = TransformationController();
    final gesture = ScaleGestureRecognizer();
    final videoKey = GlobalKey();
    const controlsKey = ValueKey('controls');
    await tester.pumpWidget(
      PlayerScrollVolume(
        isEnabled: () => true,
        onScroll: deltas.add,
        child: Stack(
          alignment: Alignment.topLeft,
          fit: StackFit.expand,
          children: [
            MouseInteractiveViewer(
              onPointerDown: (_) {},
              onPanStart: (_) {},
              onPanEnd: (_) {},
              onPanUpdate: (_) {},
              onScaleUpdate: (_) {},
              transformationController: transform,
              scaleGestureRecognizer: gesture,
              childKey: videoKey,
              child: SizedBox.expand(key: videoKey),
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: Listener(
                key: controlsKey,
                behavior: HitTestBehavior.opaque,
                child: SizedBox(width: double.infinity, height: 48),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(HardwareKeyboard.instance.isAltPressed, isTrue);
    for (final target in [videoKey, controlsKey]) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.byKey(target)),
          scrollDelta: const Offset(0, -120),
        ),
      );
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(deltas, [-120, -120]);
    await tester.pumpWidget(const SizedBox.shrink());
    gesture.dispose();
    transform.dispose();
  }, skip: !Platform.isWindows);

  testWidgets('可滚动的子控件优先接收滚轮', (tester) async {
    final controller = ScrollController();
    final deltas = <double>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PlayerScrollVolume(
          isEnabled: () => true,
          onScroll: deltas.add,
          child: ListView(
            controller: controller,
            children: const [SizedBox(height: 2000)],
          ),
        ),
      ),
    );
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(ListView)),
        scrollDelta: const Offset(0, 120),
      ),
    );
    expect(controller.offset, 120);
    expect(deltas, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('关闭调音、水平滚动和触控板平移不改变音量', (tester) async {
    var enabled = false;
    final deltas = <double>[];
    await tester.pumpWidget(
      PlayerScrollVolume(
        isEnabled: () => enabled,
        onScroll: deltas.add,
        child: const ColoredBox(color: Color(0xff000000)),
      ),
    );
    const position = Offset(20, 20);
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: position,
        scrollDelta: Offset(0, 120),
      ),
    );
    enabled = true;
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: position,
        scrollDelta: Offset(120, 0),
      ),
    );
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: position,
        scrollDelta: Offset(0, 120),
        kind: PointerDeviceKind.trackpad,
      ),
    );
    expect(deltas, isEmpty);
  });
}
