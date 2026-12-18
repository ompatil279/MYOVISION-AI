import 'dart:convert';

import 'package:flutter/services.dart';

class Vault {
  const Vault();
  static const _channel = MethodChannel('myovision/vault');
  Future<Uint8List> apply(String method, String context, Uint8List data) async {
    final result = await _channel.invokeMethod<Uint8List>(method, {
      'context': 'journal-v1/$context',
      'data': data,
    });
    if (result == null) throw StateError('No protected journal result');
    return result;
  }

  Future<Uint8List> seal(String context, String data) =>
      apply('seal', context, utf8.encode(data));
  Future<String> open(String context, Object? data) async =>
      utf8.decode(await apply('open', context, data as Uint8List));
}
