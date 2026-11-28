import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Connection settings for an OpenCode / OpenChamber server.
class OcConn {
  String url;
  String user;
  String pass;
  String dir;
  OcConn({this.url = 'http://127.0.0.1:4096', this.user = 'opencode', this.pass = '', this.dir = ''});

  Map<String, dynamic> toJson() => {'url': url, 'user': user, 'pass': pass, 'dir': dir};
  static OcConn fromJson(Map<String, dynamic> j) => OcConn(
      url: j['url'] ?? 'http://127.0.0.1:4096',
      user: j['user'] ?? 'opencode',
      pass: j['pass'] ?? '',
      dir: j['dir'] ?? '');
}

/// Server settings (including the password) live only in encrypted storage.
class OcStore {
  static const _s = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  static Future<OcConn?> load() async {
    final v = await _s.read(key: 'oc_conn');
    if (v == null) return null;
    try {
      return OcConn.fromJson(jsonDecode(v));
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(OcConn c) => _s.write(key: 'oc_conn', value: jsonEncode(c.toJson()));
  static Future<void> clear() => _s.delete(key: 'oc_conn');

  static Future<String?> model() => _s.read(key: 'oc_model');
  static Future<void> setModel(String? m) =>
      m == null ? _s.delete(key: 'oc_model') : _s.write(key: 'oc_model', value: m);
}

class OcError implements Exception {
  final String msg;
  OcError(this.msg);
  @override
  String toString() => msg;
}

class OcClient {
  final OcConn c;
  OcClient(this.c);

  String get _base {
    var u = c.url.trim();
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  Map<String, String> get _h => {
        'content-type': 'application/json',
        'accept': 'application/json',
        if (c.pass.isNotEmpty)
          'authorization': 'Basic ${base64Encode(utf8.encode('${c.user.isEmpty ? 'opencode' : c.user}:${c.pass}'))}',
      };

  Uri _u(String path, [Map<String, String>? q]) {
    final qq = <String, String>{...?q};
    if (c.dir.trim().isNotEmpty) qq['directory'] = c.dir.trim();
    return Uri.parse('$_base$path').replace(queryParameters: qq.isEmpty ? null : qq);
  }

  dynamic _decode(http.Response r) {
    if (r.statusCode == 401) throw OcError('الباسورد غلط أو السيرفر محمي (401)');
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw OcError('خطأ من السيرفر (${r.statusCode})');
    }
    if (r.body.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _get(String path, [Map<String, String>? q]) async {
    try {
      final r = await http.get(_u(path, q), headers: _h).timeout(const Duration(seconds: 20));
      return _decode(r);
    } on OcError {
      rethrow;
    } catch (_) {
      throw OcError('تعذر الاتصال بالسيرفر. تأكد إنه شغال والعنوان صح');
    }
  }

  Future<dynamic> _send(String method, String path, [Object? body, Duration? t]) async {
    try {
      final req = http.Request(method, _u(path));
      req.headers.addAll(_h);
      if (body != null) req.body = jsonEncode(body);
      final s = await req.send().timeout(t ?? const Duration(seconds: 30));
      final r = await http.Response.fromStream(s);
      return _decode(r);
    } on OcError {
      rethrow;
    } catch (_) {
      throw OcError('تعذر الاتصال بالسيرفر');
    }
  }

  /// Returns the server version.
  Future<String> health() async {
    final j = await _get('/global/health');
    if (j is Map && j['healthy'] == true) return '${j['version'] ?? ''}';
    // Older servers: fall back to listing sessions.
    await _get('/session');
    return '';
  }

  Future<List<Map<String, dynamic>>> sessions() async {
    final j = await _get('/session');
    final l = (j is List ? j : (j is Map && j['items'] is List ? j['items'] : [])) as List;
    final out = l.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    out.sort((a, b) => _upd(b).compareTo(_upd(a)));
    return out;
  }

  static int _upd(Map<String, dynamic> s) {
    final t = s['time'];
    if (t is Map) {
      final u = t['updated'] ?? t['created'];
      if (u is num) return u.toInt();
    }
    return 0;
  }

  static int updated(Map<String, dynamic> s) => _upd(s);

  Future<Map<String, dynamic>> createSession([String? title]) async {
    final j = await _send('POST', '/session', {if (title != null && title.isNotEmpty) 'title': title});
    return Map<String, dynamic>.from(j as Map);
  }

  Future<void> deleteSession(String id) => _send('DELETE', '/session/$id');

  Future<void> renameSession(String id, String title) => _send('PATCH', '/session/$id', {'title': title});

  Future<List<Map<String, dynamic>>> messages(String id) async {
    final j = await _get('/session/$id/message');
    final l = (j is List ? j : []) as List;
    return l.whereType<Map>().map((e) => _norm(e)).toList();
  }

  static Map<String, dynamic> _norm(Map e) {
    final m = Map<String, dynamic>.from(e);
    m['info'] = Map<String, dynamic>.from((m['info'] ?? {}) as Map);
    m['parts'] = ((m['parts'] ?? []) as List).whereType<Map>().map((p) => Map<String, dynamic>.from(p)).toList();
    return m;
  }

  Future<Map<String, String>> status() async {
    try {
      final j = await _get('/session/status');
      final out = <String, String>{};
      if (j is Map) {
        j.forEach((k, v) {
          out['$k'] = v is Map ? '${v['type'] ?? ''}' : '$v';
        });
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<void> prompt(String id, String text, {String? model}) async {
    final body = <String, dynamic>{
      'parts': [
        {'type': 'text', 'text': text}
      ],
    };
    if (model != null && model.contains('/')) {
      final i = model.indexOf('/');
      body['model'] = {'providerID': model.substring(0, i), 'modelID': model.substring(i + 1)};
    }
    await _send('POST', '/session/$id/prompt_async', body);
  }

  Future<void> abort(String id) => _send('POST', '/session/$id/abort');

  Future<void> permission(String sid, String pid, String response) async {
    try {
      await _send('POST', '/session/$sid/permissions/$pid', {'response': response});
    } catch (_) {
      // Newer servers use a flat endpoint.
      final r = response == 'reject' ? 'reject' : response;
      await _send('POST', '/permission/$pid/reply', {'reply': r});
    }
  }

  /// Connected providers and their models, as "provider/model" ids.
  Future<List<String>> models() async {
    final j = await _get('/config/providers');
    final out = <String>[];
    if (j is Map && j['providers'] is List) {
      for (final p in (j['providers'] as List).whereType<Map>()) {
        final pid = '${p['id']}';
        final ms = p['models'];
        if (ms is Map) {
          for (final k in ms.keys) {
            out.add('$pid/$k');
          }
        }
      }
    }
    return out;
  }

  Future<List<Map<String, dynamic>>> diff(String id) async {
    final j = await _get('/session/$id/diff');
    return (j is List ? j : []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Server-sent events stream (one JSON object per event).
  Stream<Map<String, dynamic>> events() async* {
    final client = http.Client();
    try {
      final req = http.Request('GET', _u('/event'));
      req.headers.addAll({..._h, 'accept': 'text/event-stream', 'cache-control': 'no-cache'});
      final res = await client.send(req).timeout(const Duration(seconds: 20));
      if (res.statusCode == 401) throw OcError('الباسورد غلط (401)');
      if (res.statusCode != 200) throw OcError('تعذر فتح قناة الأحداث (${res.statusCode})');
      final lines = res.stream.transform(utf8.decoder).transform(const LineSplitter());
      final buf = StringBuffer();
      await for (final line in lines) {
        if (line.startsWith('data:')) {
          buf.write(line.substring(5).trimLeft());
        } else if (line.isEmpty && buf.isNotEmpty) {
          final s = buf.toString();
          buf.clear();
          try {
            final j = jsonDecode(s);
            if (j is Map) {
              final m = Map<String, dynamic>.from(j);
              // Global stream wraps events in {directory, payload}.
              if (m['payload'] is Map) {
                yield Map<String, dynamic>.from(m['payload'] as Map);
              } else {
                yield m;
              }
            }
          } catch (_) {}
        }
      }
    } finally {
      client.close();
    }
  }
}
