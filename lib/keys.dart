import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Provider {
  final String id, name, base, model, hint;
  const Provider(this.id, this.name, this.base, this.model, this.hint);
}

/// OpenAI-compatible providers. Models are editable per provider in the app.
const List<Provider> kProviders = [
  Provider('openrouter', 'OpenRouter', 'https://openrouter.ai/api/v1',
      'nvidia/nemotron-3-ultra-550b-a55b:free', 'openrouter.ai/keys'),
  Provider('nvidia', 'NVIDIA NIM', 'https://integrate.api.nvidia.com/v1',
      'meta/llama-3.3-70b-instruct', 'build.nvidia.com'),
  Provider('groq', 'Groq', 'https://api.groq.com/openai/v1',
      'llama-3.3-70b-versatile', 'console.groq.com/keys'),
  Provider('cerebras', 'Cerebras', 'https://api.cerebras.ai/v1',
      'llama-3.3-70b', 'cloud.cerebras.ai'),
  Provider('mistral', 'Mistral', 'https://api.mistral.ai/v1',
      'mistral-small-latest', 'console.mistral.ai'),
  Provider('huggingface', 'Hugging Face', 'https://router.huggingface.co/v1',
      'meta-llama/Llama-3.3-70B-Instruct', 'huggingface.co/settings/tokens'),
  Provider('siliconflow', 'SiliconFlow', 'https://api.siliconflow.com/v1',
      'Qwen/Qwen2.5-7B-Instruct', 'cloud.siliconflow.com'),
  Provider('custom', 'مخصص (OpenAI-compatible)', '', '', 'Base URL + model'),
];

/// Keys live only in the Android Keystore-backed secure storage.
class KeyStore {
  static const _s = FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true));

  static Future<List<String>> keys(String pid) async {
    final v = await _s.read(key: 'keys_$pid');
    if (v == null) return [];
    return List<String>.from(jsonDecode(v));
  }

  static Future<void> setKeys(String pid, List<String> k) =>
      _s.write(key: 'keys_$pid', value: jsonEncode(k));

  static Future<String?> model(String pid) => _s.read(key: 'model_$pid');
  static Future<void> setModel(String pid, String m) =>
      _s.write(key: 'model_$pid', value: m);
  static Future<String?> base(String pid) => _s.read(key: 'base_$pid');
  static Future<void> setBase(String pid, String m) =>
      _s.write(key: 'base_$pid', value: m);
}
