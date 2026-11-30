import 'dart:math' as math;

import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:collection/collection.dart';
import 'package:flutter/rendering.dart' show Offset, Rect, Size;
import 'package:nativeapi/nativeapi.dart' as nativeapi;
import 'package:screen_retriever/screen_retriever.dart';

const _displayManager = nativeapi.DisplayManager.instance;

nativeapi.Rectangle calcWindowBounds() {
  final windowSize = Pref.windowSize;
  final offset = calcWindowPosition(windowSize);
  return nativeapi.Rectangle(
    x: offset.dx,
    y: offset.dy,
    width: windowSize.width,
    height: windowSize.height,
  );
}

Offset calcWindowPosition(Size windowSize) {
  final displays = _displayManager.getAll();
  final cursorPosition = _displayManager.getCursorPosition().toOffset();

  final currentDisplay =
      displays.firstWhereOrNull(
        (display) => (display.position.toOffset() & display.size.toSize())
            .contains(cursorPosition),
      ) ??
      _displayManager.getPrimary();

  return resolveWindowPosition(
    windowSize: windowSize,
    savedPosition: Pref.windowPosition,
    workAreas: displays.map((display) => display.workArea.toRect()),
    fallbackWorkArea: currentDisplay?.workArea.toRect(),
  );
}

Offset resolveWindowPosition({
  required Size windowSize,
  required Offset? savedPosition,
  required Iterable<Rect> workAreas,
  required Rect? fallbackWorkArea,
}) {
  if (savedPosition != null) {
    // Keep at least the top-left 30 logical pixels accessible on one display.
    const margin = 30.0;
    bool fits(Rect area) =>
        savedPosition.dx >= area.left &&
        savedPosition.dx <= area.right - margin &&
        savedPosition.dy >= area.top &&
        savedPosition.dy <= area.bottom - margin;
    if (workAreas.any(fits) ||
        (fallbackWorkArea != null && fits(fallbackWorkArea))) {
      return savedPosition;
    }
  }
  if (fallbackWorkArea == null) return Offset.zero;
  return Offset(
    fallbackWorkArea.left +
        math.max(0.0, (fallbackWorkArea.width - windowSize.width) / 2),
    fallbackWorkArea.top +
        math.max(0.0, (fallbackWorkArea.height - windowSize.height) / 2),
  );
}
