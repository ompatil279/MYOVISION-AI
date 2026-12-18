// Only used by probe.sh with a disposable HTTPS service and a test vault.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myovision/data/sync.dart';

import '../test/test_vault.dart';

void main() {
  test('TLS client and local server agree on wire format', () async {
    SecurityContext.defaultContext.setTrustedCertificates(
      Platform.environment['PROBE_CERT']!,
    );
    Future<String> run(SyncAction action) => syncOnce(
      consent: true,
      action: action,
      vault: const TestVault(),
      server: 'https://127.0.0.1:18769',
      token: Platform.environment['MYOVISION_SYNC_TOKEN']!,
      summary: {'sets': 3, 'seconds': 123, 'reps': 24, 'omit': 1},
    );
    expect(await run(SyncAction.upload), contains('synced'));
    expect(
      await run(SyncAction.read),
      contains('3 sets, 24 reps, 123 seconds'),
    );
    expect(await run(SyncAction.delete), contains('deleted'));
    await expectLater(run(SyncAction.read), throwsA(isA<HttpException>()));
  });
}
