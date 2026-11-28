import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'keys.dart';

class Msg {
  final String role; // user | assistant
  String text;
  final List<String> images; // data URLs, kept in memory only
  Msg(this.role, this.text, [this.images = const []]);

  /// OpenAI-style message; images become image_url parts.
  Map<String, dynamic> toJson() => images.isEmpty
      ? {'role': role, 'content': text}
      : {
          'role': role,
          'content': [
            {'type': 'text', 'text': text},
            for (final i in images)
              {'type': 'image_url', 'image_url': {'url': i}},
          ]
        };

  /// Stored form: images are dropped to keep storage small.
  Map<String, dynamic> toStore() => {
        'role': role,
        'content': images.isEmpty ? text : '$text\n[+ ${images.length} صورة]'
      };

  static Msg fromJson(Map<String, dynamic> j) => Msg(j['role'], j['content']);
}

class Api {
  static Future<String> proxyUrl() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('proxy') ?? kDefaultProxyUrl;
  }

  static Future<void> setProxy(String v) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('proxy', v.trim());
  }

  static int _rot = 0;

  static Future<String> _openai(String base, String key, String model,
      List<Map<String, dynamic>> msgs) async {
    final r = await http
        .post(Uri.parse('$base/chat/completions'),
            headers: {
              'content-type': 'application/json',
              'authorization': 'Bearer $key'
            },
            body: jsonEncode({'model': model, 'messages': msgs, 'max_tokens': 2000}))
        .timeout(const Duration(seconds: 60));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final t = j['choices']?[0]?['message']?['content'];
    if (t == null || (t as String).trim().isEmpty) throw Exception('empty');
    return t;
  }

  /// Order: the chosen provider (if any), then every provider with user keys
  /// (rotating between its keys, falling back on errors), then the default proxy.
  static Future<String> chat(List<Msg> history,
      {String model = 'auto', String system = kSystemPrompt}) async {
    final msgs = <Map<String, dynamic>>[
      {'role': 'system', 'content': system},
      for (var i = 0; i < history.length; i++)
        (i == history.length - 1 ? history[i] : Msg(history[i].role, history[i].text)).toJson(),
    ];
    final order = [...kProviders];
    if (model.startsWith('provider:')) {
      final id = model.substring(9);
      order.sort((a, b) => (a.id == id ? 0 : 1).compareTo(b.id == id ? 0 : 1));
    }
    for (final p in order) {
      final keys = await KeyStore.keys(p.id);
      if (keys.isEmpty) continue;
      final base = p.id == 'custom' ? (await KeyStore.base('custom') ?? '') : p.base;
      final m = await KeyStore.model(p.id) ?? p.model;
      if (base.isEmpty || m.isEmpty) continue;
      _rot++;
      for (var i = 0; i < keys.length; i++) {
        try {
          return await _openai(base, keys[(_rot + i) % keys.length], m, msgs);
        } catch (_) {}
      }
    }
    return _proxy(msgs, model.startsWith('provider:') ? 'auto' : model);
  }


  static List<Map<String, dynamic>> _build(List<Msg> history, String system) => [
        {'role': 'system', 'content': system},
        for (var i = 0; i < history.length; i++)
          (i == history.length - 1 ? history[i] : Msg(history[i].role, history[i].text)).toJson(),
      ];

  static Stream<String> _openaiStream(String base, String key, String model, List<Map<String, dynamic>> msgs) async* {
    final client = http.Client();
    try {
      final req = http.Request('POST', Uri.parse('$base/chat/completions'));
      req.headers.addAll({'content-type': 'application/json', 'authorization': 'Bearer $key'});
      req.body = jsonEncode({'model': model, 'messages': msgs, 'max_tokens': 4000, 'stream': true});
      final res = await client.send(req).timeout(const Duration(seconds: 40));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final acc = StringBuffer();
      await for (final line in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
        if (!line.startsWith('data:')) continue;
        final d = line.substring(5).trim();
        if (d == '[DONE]') break;
        try {
          final j = jsonDecode(d);
          final t = j['choices']?[0]?['delta']?['content'];
          if (t is String && t.isNotEmpty) {
            acc.write(t);
            yield acc.toString();
          }
        } catch (_) {}
      }
      if (acc.isEmpty) throw Exception('empty');
    } finally {
      client.close();
    }
  }

  /// Streams the growing reply text. Provider keys stream for real; the
  /// default proxy returns one answer that is revealed progressively.
  static Stream<String> chatStream(List<Msg> history,
      {String model = 'auto', String system = kSystemPrompt}) async* {
    final msgs = _build(history, system);
    final order = [...kProviders];
    if (model.startsWith('provider:')) {
      final id = model.substring(9);
      order.sort((a, b) => (a.id == id ? 0 : 1).compareTo(b.id == id ? 0 : 1));
    }
    for (final p in order) {
      final keys = await KeyStore.keys(p.id);
      if (keys.isEmpty) continue;
      final base = p.id == 'custom' ? (await KeyStore.base('custom') ?? '') : p.base;
      final m = await KeyStore.model(p.id) ?? p.model;
      if (base.isEmpty || m.isEmpty) continue;
      _rot++;
      for (var i = 0; i < keys.length; i++) {
        var got = false;
        try {
          await for (final t in _openaiStream(base, keys[(_rot + i) % keys.length], m, msgs)) {
            got = true;
            yield t;
          }
          return;
        } catch (_) {
          if (got) return;
        }
      }
    }
    final full = await _proxy(msgs, model.startsWith('provider:') ? 'auto' : model);
    for (var i = 0; i < full.length; i += 16) {
      yield full.substring(0, math.min(i + 16, full.length));
      await Future.delayed(const Duration(milliseconds: 18));
    }
    yield full;
  }

  static Future<String> _proxy(List<Map<String, dynamic>> msgs, String model) async {
    final base = await proxyUrl();
    final r = await http
        .post(Uri.parse('$base/chat'),
            headers: {'content-type': 'application/json', 'x-app-token': const String.fromEnvironment('APP_TOKEN')},
            body: jsonEncode({'model': model, 'messages': msgs.skip(1).toList(), 'system': msgs.first['content']}))
        .timeout(const Duration(seconds: 90));
    if (r.statusCode != 200) {
      throw Exception('كل الموديلات مشغولة (${r.statusCode})، جرب كمان شوية');
    }
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final t = j['choices']?[0]?['message']?['content'];
    if (t == null || (t as String).trim().isEmpty) {
      throw Exception('رد فاضي، جرب تاني');
    }
    return t;
  }
}

class Store {
  static Future<List<Msg>> loadChat([String key = 'chat']) async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(key);
    if (s == null) return [];
    return (jsonDecode(s) as List).map((e) => Msg.fromJson(e)).toList();
  }

  static Future<void> saveChat(List<Msg> m, [String key = 'chat']) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(key, jsonEncode(m.map((e) => e.toStore()).toList()));
  }

  static Future<List<Map<String, String>>> loadProjects() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('projects');
    if (s == null) return [];
    return (jsonDecode(s) as List)
        .map((e) => Map<String, String>.from(e))
        .toList();
  }

  static Future<void> saveProjects(List<Map<String, String>> l) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('projects', jsonEncode(l));
  }
}
