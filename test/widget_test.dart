import 'package:camera_platform_interface/camera_platform_interface.dart';

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:myovision/main.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/vision/motion.dart';

class EmptyCamera extends CameraPlatform {
  @override
  Future<List<CameraDescription>> availableCameras() async => [];
}

class DeniedCamera extends CameraPlatform {
  @override
  Future<List<CameraDescription>> availableCameras() async => [
    const CameraDescription(
      name: 'test',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 270,
    ),
  ];
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();
  @override
  Future<int> createCameraWithSettings(
    CameraDescription description,
    MediaSettings settings,
  ) async {
    expect(settings.enableAudio, isFalse);
    throw CameraException('CameraAccessDenied', 'Denied');
  }

  @override
  Future<void> dispose(int cameraId) async {}
}

void main() {
  sqfliteFfiInit();
  test('A stable full cycle counts once, even after a hold', () {
    final c = Counter(Lift.squat);
    final points = List<double>.filled(51, 0);
    int time = 0;
    void pose(bool bent) {
      points.setRange(33, 36, [.2, .5, 1.0]);
      points.setRange(39, 42, [.5, .5, 1.0]);
      points.setRange(45, 48, [bent ? 0.5 : .8, bent ? 0.8 : .5, 1.0]);
      for (int i = 0; i < 3; i++) {
        c.update(points, Duration(milliseconds: time += 60));
      }
    }

    pose(false);
    pose(true);
    pose(false);
    pose(false);
    expect(c.reps, 1);
    pose(true);
    time += 900;
    pose(false);
    expect(c.reps, 1);
    pose(true);
    expect(c.degrees, closeTo(90, .01));
    points[41] = .1;
    c.update(points, Duration(milliseconds: time + 100));
    expect(c.degrees, isNull);
  });
  test(
    'SQLite round trip survives closing and reopening the journal',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      Future<Journal> open() => Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: '${dir.path}/test.db',
      );
      final j = await open();
      await j.save((
        lift: Lift.curl,
        seconds: 25,
        reps: 7,
        time: DateTime(2026),
      ));
      await j.preferences(user: 'Om', mode: ThemeMode.dark, selfie: true);
      await j.db.close();
      final restored = await open();
      expect(restored.entries.single.reps, 7);
      expect(restored.name, 'Om');
      expect(restored.theme, ThemeMode.dark);
      expect(restored.front, true);
      await restored.clear();
      expect(restored.entries, isEmpty);
      await restored.db.close();
    },
  );
  for (final width in [320.0, 820.0]) {
    testWidgets('Browse, select a lift and open settings at width $width', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 840);
      addTearDown(t.view.reset);
      final j = (await t.runAsync(
        () => Journal.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
        ),
      ))!;
      addTearDown(() => j.db.close());
      if (width > 400) j.theme = ThemeMode.dark;
      await t.pumpWidget(Myovision(j));
      await t.pumpAndSettle();
      expect(find.text('Start workout'), findsOneWidget);
      Future<void> tap(String s) async {
        await t.tap(find.text(s).last);
        await t.pumpAndSettle();
      }

      final original = CameraPlatform.instance;
      CameraPlatform.instance = EmptyCamera();
      addTearDown(() => CameraPlatform.instance = original);
      await tap('Start workout');
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Save set'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      CameraPlatform.instance = DeniedCamera();
      await tap('Retry');
      expect(find.textContaining('Camera permission denied'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap('Library');
      await t.enterText(find.byType(TextField), 'biceps');
      await t.pumpAndSettle();
      await tap('Biceps curl');
      expect(find.text('3D muscle guide'), findsOneWidget);
      await tap('History');
      expect(find.text('No saved sets yet'), findsOneWidget);
      await tap('Profile');
      await tap('Settings');
      expect(find.text('Appearance'), findsOneWidget);
    });
  }
}
