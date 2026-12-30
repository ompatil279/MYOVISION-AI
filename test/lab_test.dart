import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/lab.dart';
import 'package:myovision/ui/live.dart';
import 'package:myovision/data/journal.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';

import 'test_vault.dart';
import 'widget_test.dart' show EmptyCamera;

void main() {
  sqfliteFfiInit();
  testWidgets(
    'lab launches practice in a separate camera route without recording a workout',
    (t) async {
      final original = CameraPlatform.instance;
      CameraPlatform.instance = EmptyCamera();
      addTearDown(() => CameraPlatform.instance = original);
      final j = (await t.runAsync(
        () => Journal.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
          protection: const TestVault(),
        ),
      ))!;
      addTearDown(j.db.close);
      await t.pumpWidget(MaterialApp(home: Lab(j)));
      for (final choice in ['Timing', '2s down', '2s', '1s down']) {
        await t.tap(find.text(choice));
        await t.pump();
      }
      await t.scrollUntilVisible(
        find.text('Practise 3 reps'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pump();
      await t.tap(find.text('Practise 3 reps'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(t.widget<Live>(find.byType(Live)).practice, isTrue);
      expect(t.widget<Live>(find.byType(Live)).loweringSeconds, 1);
      expect(find.text('Review'), findsOneWidget);
      expect(j.entries, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
}
