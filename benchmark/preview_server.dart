import 'dart:convert';
import 'dart:io';

import 'fake_data.dart';

/// Answers the browser preview, and serves its files.
Future<void> main(List<String> args) async {
  final picture = args.length > 1 ? File(args[1]).readAsBytesSync() : <int>[];
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 8099);
  stdout.writeln('ready');
  var n = 0;
  await for (final request in server) {
    final r = request.response;
    final path = request.uri.path;
    r.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Headers', '*')
      ..set('Access-Control-Allow-Methods', '*');
    if (!path.startsWith('/api/v1')) {
      final file = File('${args[0]}${path == '/' ? '/index.html' : path}');
      if (file.existsSync() && !path.contains('..')) {
        final ext = path.split('.').last;
        r.headers.contentType = ContentType.parse(
          const {
                'js': 'text/javascript',
                'mjs': 'text/javascript',
                'wasm': 'application/wasm',
                'json': 'application/json',
                'png': 'image/png',
              }[ext] ??
              (path == '/' || ext == 'html' ? 'text/html' : 'application/octet-stream'),
        );
        r.add(file.readAsBytesSync());
      } else {
        r.statusCode = 404;
      }
    } else if (path.startsWith('/api/v1/image/')) {
      r.headers.contentType = ContentType('image', 'jpeg');
      r.add(picture);
    } else if (request.method != 'OPTIONS') {
      r.headers.contentType = ContentType.json;
      r.write(jsonEncode(fakeAnswer(path.replaceFirst('/api/v1', ''), 'http://127.0.0.1:8099/api/v1/image', ++n,
            days: int.tryParse(request.uri.queryParameters['days'] ?? '') ?? 30)));
    }
    await r.close();
  }
}
