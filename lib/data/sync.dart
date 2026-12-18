import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'journal.dart';
import 'vault.dart';

enum SyncAction { upload, read, delete }

Uri syncUri(String address) {
  final u = Uri.parse(address.trim());
  if (u.scheme != 'https' ||
      u.host.isEmpty ||
      u.userInfo.isNotEmpty ||
      u.hasQuery ||
      u.hasFragment ||
      (u.path.isNotEmpty && u.path != '/')) {
    throw const FormatException('Use a plain HTTPS server address.');
  }
  return u.replace(path: '/v1/snapshot');
}

Map<String, int> totals(Iterable<Entry> entries) => {
  'sets': entries.length,
  'reps': entries.fold(0, (n, e) => n + e.reps),
  'seconds': entries.fold(0, (n, e) => n + e.seconds),
};

Future<String> syncOnce({
  required bool consent,
  required SyncAction action,
  required Vault vault,
  required String server,
  required String token,
  required Map<String, int> summary,
}) async {
  if (!consent) throw StateError('Consent required');
  final url = syncUri(server);
  if (!RegExp(r'^[A-Za-z0-9_-]{32,128}$').hasMatch(token)) {
    throw const FormatException('Enter your server access token.');
  }
  final verb = switch (action) {
    SyncAction.read => 'GET',
    SyncAction.delete => 'DELETE',
    SyncAction.upload => 'PUT',
  };
  final context = 'totals/${url.origin}';
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  Future<String> send() async {
    final req = await client.openUrl(verb, url);
    req.followRedirects = false;
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    if (action == SyncAction.upload) {
      final body = await vault.seal(
        context,
        jsonEncode({
          for (final k in ['sets', 'reps', 'seconds']) k: summary[k]!,
        }),
      );
      req.headers.contentType = ContentType.binary;
      req.contentLength = body.length;
      req.add(body);
    }
    final res = await req.close();
    if (res.statusCode != (action == SyncAction.read ? 200 : 204)) {
      throw HttpException('Request failed');
    }
    if (action != SyncAction.read) {
      return action == SyncAction.delete
          ? 'Remote copy deleted.'
          : 'Encrypted totals synced.';
    }
    final bytes = BytesBuilder();
    await for (final part in res) {
      if (bytes.length + part.length > 2048) {
        throw const HttpException('Invalid response');
      }
      bytes.add(part);
    }
    final decoded =
        jsonDecode(await vault.open(context, bytes.takeBytes())) as Map;
    return 'Remote copy • ${decoded["sets"] as int} sets, ${decoded["reps"] as int} reps, ${decoded["seconds"] as int} seconds.';
  }

  try {
    return await send().timeout(const Duration(seconds: 18));
  } finally {
    client.close(force: true);
  }
}
