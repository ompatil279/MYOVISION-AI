import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myovision/ui/first_session.dart';
import 'package:myovision/ui/live.dart';
import 'package:myovision/data/journal.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';

import 'test_vault.dart';
import 'widget_test.dart' show EmptyCamera;

void main() {
  sqfliteFfiInit();
  testWidgets('first session selects the exercise from focus and equipment', (
    t,
  ) async {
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
    await t.pumpWidget(MaterialApp(home: FirstSession(j)));
    await t.tap(find.text('Upper body'));
    await t.pumpAndSettle();
    await t.tap(find.text('Two dumbbells'));
    await t.pumpAndSettle();
    final start = find.textContaining('Practise ');
    await t.scrollUntilVisible(
      start,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pump();
    await t.tap(start);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(t.widget<Live>(find.byType(Live)).practice, isTrue);
    expect(find.text('Review'), findsOneWidget);
    expect(t.widget<Live>(find.byType(Live)).lift!.name, 'row');
    expect(j.entries, isEmpty);
    await t.pumpWidget(const SizedBox());
  });
}
