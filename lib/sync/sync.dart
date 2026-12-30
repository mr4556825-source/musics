import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import '../library/library.dart';

/// Windows runs the server. Android connects and syncs both directions.
class Sync {
  Sync(this.library, this.key, this.onStatus);
  final Library library;
  String key; // shared pairing code
  final void Function(String) onStatus;
  bool _busy = false;

  String _mac(String s) => Hmac(sha256, utf8.encode(key)).convert(utf8.encode(s)).toString();

  Future<HttpServer> serve([int port = 47800]) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    server.listen((req) async {
      final res = req.response;
      try {
        final t = req.headers.value('x-time') ?? '';
        final age = DateTime.now().millisecondsSinceEpoch - (int.tryParse(t) ?? 0);
        final signed = '${req.method}|${req.uri.path}?${req.uri.query}|$t';
        if (age.abs() > 300000 || req.headers.value('x-auth') != _mac(signed)) {
          res.statusCode = 401;
        } else if (req.uri.path == '/list') {
          final body = jsonEncode([
            for (final x in await library.scan()) {'name': x.name, 'hash': x.hash}
          ]);
          res.headers.set('x-auth', _mac('$t|$body'));
          res.add(utf8.encode(body));
          onStatus('Paired device connected');
        } else {
          final hash = req.uri.pathSegments.last;
          await library.scan();
          final have = library.tracks.where((x) => x.hash == hash);
          if (req.method == 'GET' && have.isNotEmpty) {
            await res.addStream(File(have.first.path).openRead());
          } else if (req.method == 'PUT' && library.folder != null) {
            if (have.isEmpty) {
              onStatus('Receiving ${req.uri.queryParameters['name']}');
              await library.receive(req.uri.queryParameters['name']!, hash, req);
              onStatus('Received and verified');
            } else {
              await req.drain<void>();
            }
          } else {
            res.statusCode = 404;
          }
        }
      } catch (e) {
        onStatus('Transfer failed; will retry');
        try {
          res.statusCode = 500;
        } catch (_) {}
      }
      try {
        await res.close();
      } catch (_) {}
    });
    return server;
  }

  Future<HttpClientResponse> _send(HttpClient c, String method, Uri uri, String t, [File? body]) async {
    final req = await c.openUrl(method, uri);
    req.headers.set('x-time', t);
    req.headers.set('x-auth', _mac('$method|${uri.path}?${uri.query}|$t'));
    if (body != null) {
      req.contentLength = await body.length();
      await req.addStream(body.openRead());
    }
    final res = await req.close();
    if (res.statusCode != 200) {
      throw HttpException(res.statusCode == 401 ? 'Not paired (check code and clocks)' : 'Error ${res.statusCode}');
    }
    return res;
  }

  Future<void> run(String host, int port) async {
    if (_busy || library.folder == null) return;
    _busy = true;
    final c = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..idleTimeout = const Duration(seconds: 5);
    Uri url(String path, [Map<String, String>? q]) =>
        Uri(scheme: 'http', host: host, port: port, path: path, queryParameters: q);
    String now() => '${DateTime.now().millisecondsSinceEpoch}';
    try {
      final mine = {for (final x in await library.scan()) x.hash: x};
      final t = now();
      final res = await _send(c, 'GET', url('/list'), t);
      final body = await utf8.decodeStream(res);
      if (res.headers.value('x-auth') != _mac('$t|$body')) {
        throw const HttpException('Unknown device rejected');
      }
      final theirs = {for (final x in jsonDecode(body) as List) x['hash'] as String: x['name'] as String};
      for (final e in theirs.entries.where((e) => !mine.containsKey(e.key))) {
        final file = await _send(c, 'GET', url('/file/${e.key}'), now());
        var got = 0;
        await library.receive(e.value, e.key, file.timeout(const Duration(seconds: 20)).map((b) {
          got += b.length;
          final pct = file.contentLength > 0 ? ' ${got * 100 ~/ file.contentLength}%' : '';
          onStatus('Receiving ${e.value}$pct');
          return b;
        }));
      }
      for (final x in mine.values.where((x) => !theirs.containsKey(x.hash))) {
        onStatus('Sending ${x.name}');
        final r = await _send(c, 'PUT', url('/file/${x.hash}', {'name': x.name}), now(), File(x.path));
        await r.drain<void>();
      }
      onStatus('Synced');
    } catch (e) {
      onStatus(e is HttpException ? e.message : 'Sync interrupted; will retry');
    } finally {
      c.close(force: true);
      _busy = false;
    }
  }
}
