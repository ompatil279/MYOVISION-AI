import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/portable.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/vision/motion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

void main() {
  sqfliteFfiInit();
  testWidgets('cancelling a backup or import never invokes the picker', (
    t,
  ) async {
    final j = (await t.runAsync(() async {
      final journal = await Journal.open(
        protection: const TestVault(),
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
      );
      await journal.save((
        lift: Lift.squat,
        seconds: 20,
        reps: 5,
        time: DateTime(2026),
      ));
      return journal;
    }))!;
    addTearDown(j.db.close);
    const channel = MethodChannel('myovision/reports');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    int calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 640);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: PortableVault(j)));
    for (final name in ['Create encrypted backup', 'Restore from file']) {
      await t.tap(find.text(name));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
    }
    expect(calls, 0);
    expect(j.entries.length, 1);
    expect(t.takeException(), isNull);
  });
}
