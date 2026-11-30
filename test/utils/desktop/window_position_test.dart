import 'dart:io';
import 'dart:ui';

import 'package:PiliPlus/utils/desktop/calc_window_position.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  test('读取整型或浮点的历史窗口记录，损坏记录使用默认值', () async {
    final dir = await Directory.systemTemp.createTemp('piliplus-window-');
    Hive.init(dir.path);
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    final box = GStorage.setting = await Hive.openBox('setting');
    await box.put(SettingBoxKey.windowPosition, [-1440, 35.5]);
    await box.put(SettingBoxKey.windowSize, [980, 700]);
    expect(Pref.windowPosition, const Offset(-1440, 35.5));
    expect(Pref.windowSize, const Size(980, 700));
    await box.put(SettingBoxKey.windowPosition, [null]);
    await box.put(SettingBoxKey.windowSize, [0.0, -1.0]);
    expect(Pref.windowPosition, isNull);
    expect(Pref.windowSize, const Size(1180, 720));
  });
  const primary = Rect.fromLTWH(0, 40, 1920, 1040);
  const right = Rect.fromLTWH(1920, 0, 1280, 900);
  const aboveLeft = Rect.fromLTWH(-1440, -900, 1440, 900);
  const size = Size(800, 600);
  Offset resolve(
    Offset? saved, {
    List<Rect> areas = const [primary, right, aboveLeft],
  }) => resolveWindowPosition(
    windowSize: size,
    savedPosition: saved,
    workAreas: areas,
    fallbackWorkArea: primary,
  );

  test('光标在主屏时仍恢复到右侧或负坐标副屏', () {
    for (final position in [
      const Offset(2200, 60),
      const Offset(-1440, -900),
    ]) {
      expect(resolve(position), position);
    }
  });
  test('副屏拔出或位置越过工作区下边界时回到主屏工作区中央', () {
    const center = Offset(560, 260);
    expect(resolve(const Offset(2200, 60), areas: [primary]), center);
    expect(resolve(const Offset(-1000, -10)), center);
    expect(resolve(null), center);
  });
  test('工作区较小时标题栏仍可见，未检测到屏幕时返回原点', () {
    expect(
      resolveWindowPosition(
        windowSize: const Size(2200, 1300),
        savedPosition: null,
        workAreas: [primary],
        fallbackWorkArea: primary,
      ),
      primary.topLeft,
    );
    expect(
      resolveWindowPosition(
        windowSize: size,
        savedPosition: null,
        workAreas: [],
        fallbackWorkArea: null,
      ),
      Offset.zero,
    );
  });
}
