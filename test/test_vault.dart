import 'dart:typed_data';

import 'package:myovision/data/vault.dart';

// Reversible test double only. The app always uses the native platform channel.
class TestVault extends Vault {
  const TestVault();
  @override
  Future<Uint8List> apply(
    String method,
    String context,
    Uint8List data,
  ) async => Uint8List.fromList(data.map((b) => b ^ 0xa5).toList());
}
