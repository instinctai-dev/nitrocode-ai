import 'package:flutter/foundation.dart';
import 'api.dart';
import 'config.dart';

/// State shared by all tabs.
class Session extends ChangeNotifier {
  final String key;
  Session({this.key = 'chat', String? system}) : system = system ?? kSystemPrompt;
  List<Msg> messages = [];
  String model = 'auto';
  String system;
  String? projectName;
  bool loaded = false;

  Future<void> load() async {
    messages = await Store.loadChat(key);
    loaded = true;
    notifyListeners();
  }

  void notify() => notifyListeners();

  void clear() {
    messages = [];
    Store.saveChat(messages, key);
    notifyListeners();
  }

  void openProject(Map<String, String> p) {
    projectName = p['name'];
    system = '$kSystemPrompt\n\nProject instructions:\n${p['instructions'] ?? ''}';
    messages = [];
    Store.saveChat(messages, key);
    notifyListeners();
  }

  /// Code blocks found in assistant replies.
  List<CodeBlock> blocks() {
    final out = <CodeBlock>[];
    final re = RegExp(r'```(\w*)\n([\s\S]*?)```');
    for (final m in messages.where((m) => m.role == 'assistant')) {
      for (final x in re.allMatches(m.text)) {
        out.add(CodeBlock(x.group(1) ?? '', x.group(2) ?? ''));
      }
    }
    return out;
  }
}

class CodeBlock {
  final String lang;
  final String code;
  CodeBlock(this.lang, this.code);
}
