import 'package:material_ui/material_ui.dart';
import 'package:myovision/data/journal.dart';
import 'package:myovision/ui/sync.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_vault.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/sync.dart';
import 'package:myovision/data/vault.dart';

void main() {
  test(
    'Reject unsafe origins and require fresh consent before network access',
    () async {
      for (final value in [
        'http://localhost',
        'https://user@host',
        'https://host/path',
        'https://host?q=a',
        'https://host#token',
      ]) {
        expect(() => syncUri(value), throwsFormatException);
      }
      expect(syncUri('https://example.org/').path, '/v1/snapshot');
      for (final action in SyncAction.values) {
        await expectLater(
          syncOnce(
            consent: false,
            action: action,
            vault: const Vault(),
            server: '',
            token: '',
            summary: {},
          ),
          throwsStateError,
        );
      }
    },
  );

  testWidgets('Cloud consent resets on action, origin or token change', (
    t,
  ) async {
    final j = (await t.runAsync(() async {
      sqfliteFfiInit();
      return Journal.open(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
        protection: const TestVault(),
      );
    }))!;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SyncSheet(j))));
    bool enabled() =>
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed != null;
    expect(enabled(), isFalse);
    for (final change in [0, 1, 2]) {
      await t.tap(find.byType(Checkbox));
      await t.pumpAndSettle();
      expect(enabled(), isTrue);
      if (change == 2) {
        await t.tap(find.text('Read'));
      } else {
        await t.enterText(
          find.byType(TextField).at(change),
          change == 0 ? 'https://example.org' : 'edited',
        );
      }
      await t.pumpAndSettle();
      expect(enabled(), isFalse);
    }
    await t.runAsync(j.db.close);
  });
}
