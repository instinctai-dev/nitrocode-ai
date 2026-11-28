import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

class Msg {
  final String role; // user | assistant
  final String text;
  Msg(this.role, this.text);
  Map<String, dynamic> toJson() => {'role': role, 'content': text};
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

  static Future<String> chat(List<Msg> history,
      {String model = 'auto', String system = kSystemPrompt}) async {
    final base = await proxyUrl();
    final body = jsonEncode({
      'model': model,
      'messages': [
        {'role': 'system', 'content': system},
        ...history.map((m) => m.toJson()),
      ],
    });
    final r = await http
        .post(Uri.parse('$base/chat'),
            headers: {'content-type': 'application/json'}, body: body)
        .timeout(const Duration(seconds: 90));
    if (r.statusCode != 200) {
      throw Exception('خطأ ${r.statusCode}');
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
    await p.setString(key, jsonEncode(m.map((e) => e.toJson()).toList()));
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
