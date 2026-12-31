import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/data/routine.dart';
import 'package:myovision/ui/live.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'widget_test.dart' show EmptyCamera;
import 'test_vault.dart';

class CountingCamera extends EmptyCamera {
  int attempts = 0;
  @override
  Future<List<CameraDescription>> availableCameras() async {
    attempts++;
    return [];
  }
}

void main() {
  sqfliteFfiInit();
  for (final mode in ['enabled', 'default', 'background', 'different']) {
    testWidgets('rest transition · $mode', (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final old = CameraPlatform.instance;
      final camera = CountingCamera();
      CameraPlatform.instance = camera;
      addTearDown(() => CameraPlatform.instance = old);
      final j = (await t.runAsync(
        () => Journal.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
          protection: const TestVault(),
        ),
      ))!;
      addTearDown(j.db.close);
      final plan = [
        const PlannedSet(Lift.squat, 5),
        PlannedSet(mode == 'different' ? Lift.curl : Lift.squat, 6),
      ];
      await t.runAsync(() async {
        await j.startRoutine(plan);
        await j.save(
          (lift: Lift.squat, seconds: 12, reps: 5, time: DateTime.now()),
          expected: j.pending!,
          restSeconds: 10,
        );
      });
      final checkpoint = j.pending!;
      await t.pumpWidget(
        MaterialApp(
          home: Live(j, plan.last.lift, plan: plan, checkpoint: checkpoint),
        ),
      );
      expect(find.text('Next · ${plan.last.description}'), findsOneWidget);
      expect(
        find.text('Last Squat · 5 / 5 reps'),
        mode == 'different' ? findsNothing : findsOneWidget,
      );
      if (mode == 'different') {
        expect(find.text(Lift.curl.view), findsOneWidget);
      }
      final toggle = find.text('Hands-free repeat');
      expect(toggle, mode == 'different' ? findsNothing : findsOneWidget);
      if (mode == 'enabled' || mode == 'background') {
        await t.ensureVisible(toggle);
        await t.pump();
        await t.tap(toggle);
        await t.pump();
        expect(
          t.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          true,
        );
        if (mode == 'background') {
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          await t.pump();
          t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          await t.pump();
        }
      }
      final minus = find.text('−15 s');
      await t.ensureVisible(minus);
      await t.pump();
      await t.tap(minus);
      await t.pump(const Duration(seconds: 2));
      await t.pump();
      expect(camera.attempts, mode == 'enabled' ? 1 : 0);
      for (int i = 0; i < 30 && j.pending == checkpoint; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await t.pump();
      }
      expect(j.pending!.restUntil, lessThan(checkpoint.restUntil));
      expect(j.entries, hasLength(1));
      await t.pumpWidget(const SizedBox());
    });
  }
}
