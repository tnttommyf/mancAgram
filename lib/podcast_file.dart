import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import 'telegram.dart';

const offlineLicenses = {'cc0-1.0', 'cc-by-4.0', 'cc-by-sa-4.0'};
Future<File> podcastFile(String url) async {
  final dir = await getApplicationSupportDirectory();
  final ext = Uri.parse(url).path.endsWith('.m4a') ? 'm4a' : 'mp3';
  return File('${dir.path}/cast-${sha256.convert(utf8.encode(url))}.$ext');
}

Future<void> saveEpisode(Json r) async {
  if (!offlineLicenses.contains(r['license'])) throw const FormatException();
  final dest = await podcastFile(r['url']);
  final tmp = File(
    '${dest.path}.${DateTime.now().microsecondsSinceEpoch}.part',
  );
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    var uri = Uri.parse(r['url']);
    for (int i = 0; i < 5; i++) {
      if (uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
        throw const FormatException();
      }
      final req = await client.getUrl(uri);
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.isRedirect) {
        uri = uri.resolve(res.headers.value('location')!);
        continue;
      }
      if (res.statusCode != 200 ||
          res.headers.contentType?.primaryType != 'audio') {
        throw const FormatException();
      }
      final file = await tmp.open(mode: FileMode.write);
      var length = 0;
      try {
        await for (final bytes in res.timeout(const Duration(seconds: 15))) {
          length += bytes.length;
          if (length > 300000000) throw const FormatException();
          await file.writeFrom(bytes);
        }
      } finally {
        await file.close();
      }
      if (length == 0 || res.contentLength > 0 && length != res.contentLength) {
        throw const FormatException();
      }
      await tmp.rename(dest.path);
      return;
    }
    throw const FormatException();
  } finally {
    client.close(force: true);
    if (await tmp.exists()) await tmp.delete();
  }
}
