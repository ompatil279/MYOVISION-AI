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
}
