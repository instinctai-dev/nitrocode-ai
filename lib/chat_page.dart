import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'config.dart';
import 'keys.dart';
import 'keys_page.dart';
import 'files.dart';
import 'shared.dart';
import 'theme.dart';

class ChatPage extends StatelessWidget {
  final Session session;
  const ChatPage({super.key, required this.session});
  @override
  Widget build(BuildContext context) => ChatBody(session: session, home: true);
}

class ChatBody extends StatefulWidget {
  final Session session;
  final bool home;
  const ChatBody({super.key, required this.session, this.home = false});
  @override
  State<ChatBody> createState() => _ChatBodyState();
}

class _ChatBodyState extends State<ChatBody> {
  final ctrl = TextEditingController();
  final scroll = ScrollController();
  bool busy = false;
  bool stopped = false;
  final List<Picked> pending = [];
  Session get s => widget.session;

  @override
  void initState() {
    super.initState();
    s.addListener(_r);
    if (!s.loaded) s.load();
  }

  @override
  void dispose() {
    s.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  Future<void> send([String? preset]) async {
    var t = (preset ?? ctrl.text).trim();
    if ((t.isEmpty && pending.isEmpty) || busy) return;
    ctrl.clear();
    final imgs = <String>[];
    for (final p in pending) {
      if (p.image != null) {
        imgs.add(p.image!);
      } else if (p.text != null) {
        t = '$t\n\nملف: ${p.name}\n```\n${p.text}\n```';
      }
    }
    if (t.trim().isEmpty) t = 'حلل الصورة دي';
    pending.clear();
    s.messages.add(Msg('user', t, imgs));
    setState(() => busy = true);
    _down();
    final reply = Msg('assistant', '');
    s.messages.add(reply);
    stopped = false;
    try {
      await for (final t in Api.chatStream(s.messages.sublist(0, s.messages.length - 1), model: s.model, system: s.system)) {
        if (stopped || !mounted) break;
        reply.text = t;
        setState(() {});
        _down();
      }
      if (reply.text.trim().isEmpty && !stopped) reply.text = '⚠️ رد فاضي، جرب تاني';
    } catch (e) {
      final m = e.toString().replaceFirst('Exception: ', '');
      reply.text = reply.text.isEmpty ? '⚠️ $m' : '${reply.text}\n\n⚠️ $m';
    }
    if (reply.text.isEmpty) s.messages.remove(reply);
    await Store.saveChat(s.messages, s.key);
    if (mounted) setState(() => busy = false);
    s.notify();
    _down();
  }

  void _down() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          scroll.animateTo(scroll.position.maxScrollExtent + 200,
              duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _top(),
      Expanded(child: s.messages.isEmpty ? _empty() : _list()),
      _chips(),
      _composer(),
    ]);
  }

  Widget _top() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Row(children: [
          IconButton(icon: const Icon(Icons.menu), onPressed: _menu),
          Expanded(
              child: Center(
                  child: Text(s.projectName ?? 'NitroCode AI', style: serif(17)))),
          IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () {
                s.clear();
              }),
        ]),
      );

  Widget _empty() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Burst(size: 72),
          const SizedBox(height: 14),
          Text('NitroCode AI', style: serif(30)),
          const SizedBox(height: 4),
          Text('اسألني أي حاجة عن البرمجة', style: const TextStyle(color: kMuted)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(20)),
            child: const Text('الخطة المجانية', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  Widget _list() => ListView.builder(
        controller: scroll,
        padding: const EdgeInsets.all(16),
        itemCount: s.messages.length + (busy && (s.messages.isEmpty || s.messages.last.role == 'user') ? 1 : 0),
        itemBuilder: (c, i) {
          if (i >= s.messages.length) {
            return const Padding(
                padding: EdgeInsets.all(12),
                child: Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: kRed))));
          }
          return _bubble(s.messages[i]);
        },
      );

  Widget _bubble(Msg m) {
    final user = m.role == 'user';
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: user ? kInk : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: user ? null : Border.all(color: kCard),
        ),
        child: user
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final im in m.images)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(base64Decode(im.split(',').last), height: 140, fit: BoxFit.cover),
                    ),
                  ),
                Text(m.text, style: const TextStyle(color: Colors.white, height: 1.5)),
              ])
            : RichReply(text: m.text),
      ),
    );
  }

  Widget _chips() => pending.isEmpty
      ? const SizedBox.shrink()
      : Container(
          height: 44,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final p in List.of(pending))
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: InputChip(
                  avatar: Icon(p.image != null ? Icons.image_outlined : Icons.description_outlined, size: 16),
                  label: Text(p.name, style: const TextStyle(fontSize: 12)),
                  onDeleted: () => setState(() => pending.remove(p)),
                ),
              ),
          ]),
        );

  Future<void> _pick(Future<List<Picked>> f) async {
    Navigator.pop(context);
    try {
      final r = await f;
      if (r.isNotEmpty) setState(() => pending.addAll(r));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر اختيار الملف')));
      }
    }
  }

  Widget _composer() => Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12)]),
        child: Row(children: [
          IconButton(icon: const Icon(Icons.add), onPressed: _addSheet),
          Expanded(
            child: TextField(
              controller: ctrl,
              minLines: 1,
              maxLines: 5,
              onSubmitted: (_) => send(),
              decoration: const InputDecoration(
                  hintText: 'اكتب رسالتك...', border: InputBorder.none),
            ),
          ),
          InkWell(
            onTap: _modelSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
              child: Text(s.model == 'auto' ? 'تلقائي' : s.model.startsWith('provider:') ? s.model.substring(9) : s.model.split('/').last.split(':').first,
                  style: const TextStyle(fontSize: 11)),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => busy ? setState(() => stopped = true) : send(),
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: kRed, shape: BoxShape.circle),
              child: Icon(busy ? Icons.stop : Icons.arrow_upward, color: Colors.white),
            ),
          ),
        ]),
      );

  void _modelSheet() => showModalBottomSheet(
        context: context,
        backgroundColor: kCream,
        builder: (_) => Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 12),
              Text('اختار الموديل', style: serif(18)),
              for (final p in kProviders.where((p) => p.id != 'custom'))
                ListTile(
                  title: Text('${p.name} (مفاتيحي)', style: const TextStyle(fontSize: 14)),
                  trailing: s.model == 'provider:${p.id}' ? const Icon(Icons.check, color: kRed) : null,
                  onTap: () {
                    setState(() => s.model = 'provider:${p.id}');
                    Navigator.pop(context);
                  },
                ),
              for (final m in kModels)
                ListTile(
                  title: Text(m == 'auto' ? 'تلقائي (الأفضل المتاح)' : m, style: const TextStyle(fontSize: 14)),
                  trailing: s.model == m ? const Icon(Icons.check, color: kRed) : null,
                  onTap: () {
                    setState(() => s.model = m);
                    Navigator.pop(context);
                  },
                ),
            ]),
          ),
        ),
      );

  void _addSheet() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: kCream,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (_) => Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('أضف للجلسة', style: serif(18)),
                const SizedBox(height: 14),
                Row(children: [
                  _tile(Icons.attach_file, 'ملفات', () => _pick(Files.pickFiles())),
                  _tile(Icons.image_outlined, 'صور', () => _pick(Files.pickImages())),
                  _tile(Icons.photo_camera_outlined, 'كاميرا', () => _pick(Files.pickImages(camera: true))),
                ]),
                const SizedBox(height: 8),
                _row(Icons.layers_outlined, 'مشروع', s.projectName ?? 'بدون'),
                _row(Icons.pan_tool_outlined, 'الصلاحيات', 'يدوي'),
                _row(Icons.extension_outlined, 'الموصلات', ''),
                _row(Icons.description_outlined, 'المهارات', ''),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    const Icon(Icons.psychology_outlined),
                    const SizedBox(width: 12),
                    const Expanded(child: Text('الذاكرة', style: TextStyle(fontWeight: FontWeight.w600))),
                    Switch(value: true, activeColor: kRed, onChanged: null),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _tile(IconData i, String t, VoidCallback onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [Icon(i), const SizedBox(height: 6), Text(t, style: const TextStyle(fontSize: 12))]),
        )),
      );

  Widget _row(IconData i, String t, String v) => Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(i, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600))),
          Text(v, style: const TextStyle(color: kMuted)),
        ]),
      );

  void _menu() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const KeysPage()));
}

/// Renders text with fenced code blocks as copyable dark cards.
class RichReply extends StatelessWidget {
  final String text;
  const RichReply({super.key, required this.text});
  @override
  Widget build(BuildContext context) {
    final parts = text.split('```');
    final w = <Widget>[];
    for (var i = 0; i < parts.length; i++) {
      var p = parts[i];
      if (i.isOdd) {
        final nl = p.indexOf('\n');
        final lang = nl > 0 ? p.substring(0, nl).trim() : '';
        final code = nl >= 0 ? p.substring(nl + 1) : p;
        w.add(CodeCard(lang: lang, code: code.trimRight()));
      } else if (p.trim().isNotEmpty) {
        w.add(_Md(text: p.trim()));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: w);
  }
}

class CodeCard extends StatelessWidget {
  final String lang, code;
  const CodeCard({super.key, required this.lang, required this.code});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
            child: Row(children: [
              Text(lang.isEmpty ? 'code' : lang, style: const TextStyle(color: Colors.white60, fontSize: 12)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.ios_share, size: 18, color: Colors.white70),
                onPressed: () => Files.shareBlock(CodeBlock(lang, code), 0),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 18, color: Colors.white70),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: code));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
                },
              ),
            ]),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: SelectableText(code,
                  style: const TextStyle(fontFamily: 'monospace', color: Color(0xFFEDEAE3), fontSize: 12.5, height: 1.5)),
            ),
          ),
        ]),
      );
}

/// Light markdown: headings, bullets, **bold** and `inline code`.
class _Md extends StatelessWidget {
  final String text;
  const _Md({required this.text});

  List<InlineSpan> _inline(String t, TextStyle base) {
    final out = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|`([^`\n]+)`');
    var i = 0;
    for (final m in re.allMatches(t)) {
      if (m.start > i) out.add(TextSpan(text: t.substring(i, m.start)));
      if (m.group(1) != null) {
        out.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w700)));
      } else {
        out.add(TextSpan(
            text: m.group(2),
            style: TextStyle(fontFamily: 'monospace', fontSize: (base.fontSize ?? 14) - 1, backgroundColor: kCard)));
      }
      i = m.end;
    }
    if (i < t.length) out.add(TextSpan(text: t.substring(i)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (final line in text.split('\n')) {
      if (line.trim().isEmpty) {
        rows.add(const SizedBox(height: 6));
        continue;
      }
      final h = RegExp(r'^(#{1,4})\s+(.*)').firstMatch(line);
      if (h != null) {
        rows.add(Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: SelectableText(h.group(2)!, style: serif(h.group(1)!.length <= 2 ? 19 : 16))));
        continue;
      }
      final b = RegExp(r'^\s*(?:[-*]|\d+\.)\s+(.*)').firstMatch(line);
      const base = TextStyle(height: 1.6, color: kInk);
      if (b != null) {
        rows.add(Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 9, left: 8), child: Icon(Icons.circle, size: 5, color: kRed)),
              Expanded(child: SelectableText.rich(TextSpan(style: base, children: _inline(b.group(1)!, base)))),
            ])));
      } else {
        rows.add(SelectableText.rich(TextSpan(style: base, children: _inline(line, base))));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }
}
