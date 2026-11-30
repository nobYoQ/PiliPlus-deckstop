import 'dart:io' show Platform;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:win32/win32.dart'
    show GetAsyncKeyState, VK_CONTROL, VK_MENU, VK_SHIFT;

enum MouseWheelModifier {
  none,
  control,
  shift,
  alt;

  static MouseWheelModifier get current {
    if (Platform.isWindows) {
      // Alt+Tab can deliver key-up to another window. Read the down bit at scroll time.
      if (GetAsyncKeyState(VK_CONTROL) & 0x8000 != 0) return control;
      if (GetAsyncKeyState(VK_SHIFT) & 0x8000 != 0) return shift;
      if (GetAsyncKeyState(VK_MENU) & 0x8000 != 0) return alt;
    } else {
      final keyboard = HardwareKeyboard.instance;
      if (keyboard.isControlPressed) return control;
      if (keyboard.isShiftPressed) return shift;
      if (keyboard.isAltPressed) return alt;
    }
    return none;
  }
}

class PlayerScrollVolume extends StatelessWidget {
  const PlayerScrollVolume({
    super.key,
    required this.isEnabled,
    required this.onScroll,
    required this.child,
  });

  final ValueGetter<bool> isEnabled;
  final ValueChanged<double> onScroll;
  final Widget child;

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent &&
        event.kind != PointerDeviceKind.trackpad &&
        event.scrollDelta.dy != 0 &&
        isEnabled() &&
        MouseWheelModifier.current == MouseWheelModifier.none) {
      GestureBinding.instance.pointerSignalResolver.register(event, (_) {
        onScroll(event.scrollDelta.dy);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(onPointerSignal: _onPointerSignal, child: child);
  }
}
