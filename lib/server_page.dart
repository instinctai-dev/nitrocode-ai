import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'chat_page.dart';
import 'oc.dart';
import 'theme.dart';

/// Tab: connect to an OpenCode / OpenChamber server and code for real.
class ServerPage extends StatefulWidget {
  const ServerPage({super.key});
  @override
  State<ServerPage> createState() => _ServerPageState();
}

class _ServerPageState extends State<ServerPage> {
  OcConn? conn;
  OcClient? client;
  bool loading = true;
  String? err;
  String version = '';
  List<Map<String, dynamic>> sessions = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final c = await OcStore.load();
    if (c == null) {
      if (mounted) setState(() => loading = false);
      return;
    }
    conn = c;
    client = OcClient(c);
    await _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      loading = true;
      err = null;
    });
    try {
      version = await client!.health();
      sessions = await client!.sessions();
    } catch (e) {
      err = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _new() async {
    try {
      final s = await client!.createSession();
      await _open(s);
    } catch (e) {
      _snack(e.toString());
    }
  }

  Future<void> _open(Map<String, dynamic> s) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => SessionView(client: client!, session: s)));
    _refresh();
  }

  void _snack(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _disconnect() async {
    await OcStore.clear();
    setState(() {
      conn = null;
      client = null;
      sessions = [];
      err = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (loading && conn == null) return const Center(child: CircularProgressIndicator(color: kRed));
    if (conn == null) {
      return ConnectForm(onDone: (c) {
        conn = c;
        client = OcClient(c);
        _refresh();
      });
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
        child: Row(children: [
          Expanded(child: Text('السيرفر', style: serif(28))),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                final c = await Navigator.push<OcConn>(
                    context,
                    MaterialPageRoute(
                        builder: (_) => Directionality(
                            textDirection: TextDirection.rtl,
                            child: Scaffold(
                                appBar: AppBar(backgroundColor: kCream, title: Text('إعدادات السيرفر', style: serif(18))),
                                body: ConnectForm(initial: conn, onDone: (c) => Navigator.pop(context, c))))));
                if (c != null) {
                  conn = c;
                  client = OcClient(c);
                  _refresh();
                }
              } else {
                _disconnect();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('تعديل الاتصال')),
              PopupMenuItem(value: 'out', child: Text('قطع الاتصال')),
            ],
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Row(children: [
          Icon(Icons.circle, size: 10, color: err == null ? Colors.green : kRed),
          const SizedBox(width: 6),
          Expanded(
              child: Text(
                  err ?? 'متصل ${version.isEmpty ? '' : 'v$version'}  •  ${conn!.url}',
                  style: const TextStyle(color: kMuted, fontSize: 12),
                  textDirection: TextDirection.ltr,
                  overflow: TextOverflow.ellipsis)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kRed, padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: err == null ? _new : null,
            icon: const Icon(Icons.add),
            label: const Text('جلسة جديدة'),
          ),
        ),
      ),
      Expanded(
        child: loading
            ? const Center(child: CircularProgressIndicator(color: kRed))
            : sessions.isEmpty
                ? Center(
                    child: Text(err == null ? 'مفيش جلسات لسه' : 'اضغط تحديث بعد ما تشغل السيرفر',
                        style: const TextStyle(color: kMuted)))
                : RefreshIndicator(
                    color: kRed,
                    onRefresh: _refresh,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: sessions.length,
                      itemBuilder: (c, i) => _tile(sessions[i]),
                    ),
                  ),
      ),
    ]);
  }

  Widget _tile(Map<String, dynamic> s) {
    final title = (s['title'] ?? '').toString();
    final u = OcClient.updated(s);
    final when = u == 0 ? '' : _ago(DateTime.fromMillisecondsSinceEpoch(u));
    return Dismissible(
      key: ValueKey(s['id']),
      direction: DismissDirection.endToStart,
      background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 20),
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(color: kRed, borderRadius: BorderRadius.circular(16)),
          child: const Icon(Icons.delete_outline, color: Colors.white)),
      confirmDismiss: (_) async {
        return await showDialog<bool>(
                context: context,
                builder: (_) => Directionality(
                      textDirection: TextDirection.rtl,
                      child: AlertDialog(
                        title: const Text('حذف الجلسة؟'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لا')),
                          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
                        ],
                      ),
                    )) ??
            false;
      },
      onDismissed: (_) async {
        sessions.removeWhere((x) => x['id'] == s['id']);
        try {
          await client!.deleteSession('${s['id']}');
        } catch (e) {
          _snack(e.toString());
        }
        setState(() {});
      },
      child: InkWell(
        onTap: () => _open(s),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kCard)),
          child: Row(children: [
            const Icon(Icons.terminal, color: kRed),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title.isEmpty ? 'جلسة بدون عنوان' : title,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (when.isNotEmpty) Text(when, style: const TextStyle(color: kMuted, fontSize: 12)),
            ])),
            const Icon(Icons.chevron_left, color: kMuted),
          ]),
        ),
      ),
    );
  }

  static String _ago(DateTime d) {
    final x = DateTime.now().difference(d);
    if (x.inMinutes < 1) return 'دلوقتي';
    if (x.inMinutes < 60) return 'من ${x.inMinutes} دقيقة';
    if (x.inHours < 24) return 'من ${x.inHours} ساعة';
    return 'من ${x.inDays} يوم';
  }
}

class ConnectForm extends StatefulWidget {
  final OcConn? initial;
  final void Function(OcConn) onDone;
  const ConnectForm({super.key, this.initial, required this.onDone});
  @override
  State<ConnectForm> createState() => _ConnectFormState();
}

class _ConnectFormState extends State<ConnectForm> {
  late final url = TextEditingController(text: widget.initial?.url ?? 'http://127.0.0.1:4096');
  late final user = TextEditingController(text: widget.initial?.user ?? 'opencode');
  late final pass = TextEditingController(text: widget.initial?.pass ?? '');
  late final dir = TextEditingController(text: widget.initial?.dir ?? '');
  bool busy = false, hide = true;
  String? msg;

  Future<void> _go() async {
    final c = OcConn(url: url.text.trim(), user: user.text.trim(), pass: pass.text, dir: dir.text.trim());
    setState(() {
      busy = true;
      msg = null;
    });
    try {
      await OcClient(c).health();
      await OcStore.save(c);
      widget.onDone(c);
    } catch (e) {
      msg = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        if (widget.initial == null) ...[
          const SizedBox(height: 10),
          const Center(child: Burst(size: 56)),
          const SizedBox(height: 12),
          Center(child: Text('اربط سيرفر OpenCode', style: serif(24))),
          const SizedBox(height: 8),
          const Text(
              'شغل opencode serve (أو OpenChamber) وادخل العنوان والباسورد هنا. بعدها NitroCode يبرمج فعلاً: يعدل ملفات ويشغل أوامر على السيرفر. الباسورد بيتخزن مشفر على جهازك بس.',
              style: TextStyle(color: kMuted, height: 1.5)),
          const SizedBox(height: 18),
        ],
        TextField(
            controller: url,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'عنوان السيرفر', hintText: 'http://127.0.0.1:4096')),
        const SizedBox(height: 8),
        TextField(
            controller: user,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'اسم المستخدم (الافتراضي opencode)')),
        const SizedBox(height: 8),
        TextField(
            controller: pass,
            obscureText: hide,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
                labelText: 'الباسورد (OPENCODE_SERVER_PASSWORD)',
                suffixIcon: IconButton(
                    icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => hide = !hide)))),
        const SizedBox(height: 8),
        TextField(
            controller: dir,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'مجلد المشروع (اختياري)', hintText: '/root/myproject')),
        const SizedBox(height: 16),
        if (msg != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(msg!, style: const TextStyle(color: kRed))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kRed, padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: busy ? null : _go,
          child: busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('اتصال'),
        ),
      ]);
}

/// One OpenCode session: live messages, tool calls, permissions.
class SessionView extends StatefulWidget {
  final OcClient client;
  final Map<String, dynamic> session;
  const SessionView({super.key, required this.client, required this.session});
  @override
  State<SessionView> createState() => _SessionViewState();
}

class _SessionViewState extends State<SessionView> {
  final ctrl = TextEditingController();
  final scroll = ScrollController();
  List<Map<String, dynamic>> msgs = [];
  final perms = <Map<String, dynamic>>[];
  bool busy = false, loading = true, live = false, disposed = false;
  String? err, model, title;
  StreamSubscription? sub;
  Timer? poll, debounce;

  String get sid => '${widget.session['id']}';

  @override
  void initState() {
    super.initState();
    title = widget.session['title']?.toString();
    OcStore.model().then((m) => model = m);
    _load().then((_) => _listen());
  }

  @override
  void dispose() {
    disposed = true;
    sub?.cancel();
    poll?.cancel();
    debounce?.cancel();
    super.dispose();
  }

  void _set(VoidCallback f) {
    if (!disposed && mounted) setState(f);
  }

  Future<void> _load() async {
    try {
      final m = await widget.client.messages(sid);
      final st = await widget.client.status();
      _set(() {
        msgs = m;
        busy = (st[sid] ?? 'idle') != 'idle' && st[sid] != '';
        loading = false;
        err = null;
      });
      _down();
    } catch (e) {
      _set(() {
        loading = false;
        err = e.toString();
      });
    }
  }

  void _listen() {
    sub?.cancel();
    sub = widget.client.events().listen(_onEvent, onError: (_) {
      _set(() => live = false);
      _retry();
    }, onDone: () {
      _set(() => live = false);
      _retry();
    });
    _set(() => live = true);
  }

  void _retry() {
    Future.delayed(const Duration(seconds: 3), () {
      if (!disposed) _listen();
    });
  }

  void _refetchSoon() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  String? _evSid(Map<String, dynamic> p) {
    final pr = p['properties'];
    if (pr is! Map) return null;
    if (pr['sessionID'] != null) return '${pr['sessionID']}';
    if (pr['part'] is Map && pr['part']['sessionID'] != null) return '${pr['part']['sessionID']}';
    if (pr['info'] is Map && pr['info']['sessionID'] != null) return '${pr['info']['sessionID']}';
    return null;
  }

  void _onEvent(Map<String, dynamic> e) {
    final type = '${e['type']}';
    final pr = e['properties'] is Map ? Map<String, dynamic>.from(e['properties']) : <String, dynamic>{};
    final es = _evSid(e);
    if (es != null && es != sid) return;
    switch (type) {
      case 'message.part.updated':
        final part = Map<String, dynamic>.from(pr['part'] as Map);
        final mid = '${part['messageID']}';
        final i = msgs.indexWhere((m) => '${m['info']['id']}' == mid);
        if (i < 0) {
          _refetchSoon();
          return;
        }
        final parts = msgs[i]['parts'] as List;
        final j = parts.indexWhere((p) => '${p['id']}' == '${part['id']}');
        _set(() {
          if (j >= 0) {
            parts[j] = part;
          } else {
            parts.add(part);
          }
          busy = true;
        });
        _down();
        break;
      case 'message.part.delta':
        final mid = '${pr['messageID']}';
        final i = msgs.indexWhere((m) => '${m['info']['id']}' == mid);
        if (i < 0) return;
        final parts = msgs[i]['parts'] as List;
        final j = parts.indexWhere((p) => '${p['id']}' == '${pr['partID']}');
        if (j < 0) {
          _refetchSoon();
          return;
        }
        final f = '${pr['field'] ?? 'text'}';
        _set(() => parts[j][f] = '${parts[j][f] ?? ''}${pr['delta'] ?? ''}');
        _down();
        break;
      case 'message.updated':
        final info = Map<String, dynamic>.from(pr['info'] as Map);
        final i = msgs.indexWhere((m) => '${m['info']['id']}' == '${info['id']}');
        _set(() {
          if (i >= 0) {
            msgs[i]['info'] = info;
          } else {
            msgs.add({'info': info, 'parts': <Map<String, dynamic>>[]});
          }
        });
        if (i < 0) _refetchSoon();
        break;
      case 'session.idle':
        _set(() => busy = false);
        _refetchSoon();
        break;
      case 'session.status':
        final st = pr['status'];
        final t = st is Map ? '${st['type']}' : '$st';
        _set(() => busy = t != 'idle');
        if (t == 'idle') _refetchSoon();
        break;
      case 'session.updated':
        final inf = pr['info'];
        if (inf is Map && inf['title'] != null) _set(() => title = '${inf['title']}');
        break;
      case 'session.error':
        _set(() => busy = false);
        _refetchSoon();
        break;
      case 'permission.updated':
      case 'permission.asked':
        final id = '${pr['id'] ?? pr['requestID'] ?? ''}';
        if (id.isNotEmpty && !perms.any((p) => p['id'] == id)) {
          _set(() => perms.add({
                'id': id,
                'title': '${pr['title'] ?? pr['permission'] ?? pr['type'] ?? 'طلب صلاحية'}',
                'detail': '${pr['patterns'] ?? pr['pattern'] ?? ''}',
              }));
        }
        break;
      case 'permission.replied':
        final id = '${pr['permissionID'] ?? pr['requestID'] ?? ''}';
        _set(() => perms.removeWhere((p) => p['id'] == id));
        break;
    }
  }

  Future<void> _send() async {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();
    _set(() {
      busy = true;
      msgs.add({
        'info': {'id': 'local-${DateTime.now().microsecondsSinceEpoch}', 'role': 'user'},
        'parts': [
          {'id': 'p', 'type': 'text', 'text': t}
        ]
      });
    });
    _down();
    try {
      await widget.client.prompt(sid, t, model: model);
      // Safety net if the event stream is down.
      poll?.cancel();
      poll = Timer.periodic(const Duration(seconds: 3), (_) async {
        if (!busy) {
          poll?.cancel();
          return;
        }
        if (!live) await _load();
      });
    } catch (e) {
      _set(() {
        busy = false;
        err = e.toString();
      });
    }
  }

  Future<void> _stop() async {
    try {
      await widget.client.abort(sid);
    } catch (_) {}
    _set(() => busy = false);
  }

  void _down() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          final max = scroll.position.maxScrollExtent;
          if (max - scroll.offset < 400) scroll.jumpTo(max);
        }
      });

  Future<void> _pickModel() async {
    List<String> list = [];
    try {
      list = await widget.client.models();
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: kCream,
      isScrollControlled: true,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
            child: ListView(shrinkWrap: true, children: [
              Padding(padding: const EdgeInsets.all(16), child: Text('اختار الموديل', style: serif(18))),
              ListTile(
                  title: const Text('افتراضي السيرفر'),
                  trailing: model == null ? const Icon(Icons.check, color: kRed) : null,
                  onTap: () {
                    setState(() => model = null);
                    OcStore.setModel(null);
                    Navigator.pop(context);
                  }),
              for (final m in list)
                ListTile(
                    dense: true,
                    title: Text(m, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 13)),
                    trailing: model == m ? const Icon(Icons.check, color: kRed) : null,
                    onTap: () {
                      setState(() => model = m);
                      OcStore.setModel(m);
                      Navigator.pop(context);
                    }),
              if (list.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('مفيش موديلات متاحة. اربط مزود على السيرفر (opencode auth login).', style: TextStyle(color: kMuted))),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: kCream,
            title: Text((title == null || title!.isEmpty) ? 'جلسة جديدة' : title!, style: serif(16), maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.circle, size: 9, color: live ? Colors.green : kMuted)),
              IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
            ],
          ),
          body: Column(children: [
            for (final p in perms) _permCard(p),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator(color: kRed))
                  : msgs.isEmpty
                      ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Burst(size: 52),
                          const SizedBox(height: 10),
                          Text(err ?? 'قوله إيه اللي تعمله في المشروع', style: TextStyle(color: err == null ? kMuted : kRed)),
                        ]))
                      : ListView.builder(
                          controller: scroll,
                          padding: const EdgeInsets.all(14),
                          itemCount: msgs.length + (busy ? 1 : 0),
                          itemBuilder: (c, i) => i == msgs.length
                              ? const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: Align(
                                      alignment: Alignment.centerRight,
                                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kRed))))
                              : _msg(msgs[i]),
                        ),
            ),
            if (err != null && msgs.isNotEmpty)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(err!, style: const TextStyle(color: kRed, fontSize: 12))),
            _composer(),
          ]),
        ),
      );

  Widget _permCard(Map<String, dynamic> p) => Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF3D6), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('صلاحية مطلوبة: ${p['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          if ('${p['detail']}'.isNotEmpty && p['detail'] != '[]')
            Text('${p['detail']}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 12, color: kMuted)),
          const SizedBox(height: 6),
          Row(children: [
            for (final o in const [['once', 'مرة'], ['always', 'دايماً'], ['reject', 'رفض']])
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: OutlinedButton(
                  onPressed: () async {
                    try {
                      await widget.client.permission(sid, '${p['id']}', o[0]);
                    } catch (e) {
                      _set(() => err = e.toString());
                    }
                    _set(() => perms.remove(p));
                  },
                  child: Text(o[1]),
                ),
              ),
          ]),
        ]),
      );

  Widget _msg(Map<String, dynamic> m) {
    final role = '${m['info']['role']}';
    final parts = (m['parts'] as List).cast<Map<String, dynamic>>();
    if (role == 'user') {
      final t = parts.where((p) => p['type'] == 'text' && p['synthetic'] != true).map((p) => '${p['text']}').join('\n');
      if (t.trim().isEmpty) return const SizedBox.shrink();
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(18)),
          child: SelectableText(t, style: const TextStyle(color: Colors.white, height: 1.5)),
        ),
      );
    }
    final w = <Widget>[];
    for (final p in parts) {
      final ty = '${p['type']}';
      if (ty == 'text') {
        final t = '${p['text'] ?? ''}';
        if (t.trim().isNotEmpty) w.add(RichReply(text: t));
      } else if (ty == 'reasoning') {
        final t = '${p['text'] ?? ''}';
        if (t.trim().isNotEmpty) {
          w.add(Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              dense: true,
              title: const Text('تفكير', style: TextStyle(color: kMuted, fontSize: 12)),
              children: [Text(t, style: const TextStyle(color: kMuted, fontSize: 12, height: 1.5))],
            ),
          ));
        }
      } else if (ty == 'tool') {
        w.add(ToolCard(part: p));
      }
    }
    final er = m['info']['error'];
    if (er is Map) {
      final d = er['data'];
      w.add(Text('⚠️ ${d is Map ? (d['message'] ?? er['name']) : er['name']}', style: const TextStyle(color: kRed)));
    }
    if (w.isEmpty) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.94),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kCard)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: w),
      ),
    );
  }

  Widget _composer() => Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12)]),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: ctrl,
              minLines: 1,
              maxLines: 5,
              decoration: const InputDecoration(hintText: 'اكتب المهمة...', border: InputBorder.none, contentPadding: EdgeInsets.symmetric(horizontal: 8)),
            ),
          ),
          InkWell(
            onTap: _pickModel,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 110),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
              child: Text(model == null ? 'الموديل' : model!.split('/').last,
                  maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11)),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: busy ? _stop : _send,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: busy ? kInk : kRed, shape: BoxShape.circle),
              child: Icon(busy ? Icons.stop : Icons.arrow_upward, color: Colors.white),
            ),
          ),
        ]),
      );
}

/// Collapsible card for one tool call (bash, edit, write, read...).
class ToolCard extends StatelessWidget {
  final Map<String, dynamic> part;
  const ToolCard({super.key, required this.part});

  @override
  Widget build(BuildContext context) {
    final tool = '${part['tool']}';
    final st = part['state'] is Map ? Map<String, dynamic>.from(part['state']) : <String, dynamic>{};
    final status = '${st['status']}';
    final input = st['input'] is Map ? Map<String, dynamic>.from(st['input']) : <String, dynamic>{};
    final output = '${st['output'] ?? st['error'] ?? ''}';
    final summary = '${input['command'] ?? input['filePath'] ?? input['path'] ?? input['pattern'] ?? input['url'] ?? st['title'] ?? ''}';
    final icon = switch (tool) {
      'bash' => Icons.terminal,
      'edit' || 'write' || 'patch' || 'multiedit' => Icons.edit_note,
      'read' => Icons.description_outlined,
      'grep' || 'glob' || 'list' => Icons.search,
      'webfetch' => Icons.public,
      _ => Icons.build_outlined,
    };
    final color = status == 'error' ? kRed : (status == 'completed' ? Colors.green : kMuted);
    final body = <Widget>[];
    if (tool == 'bash' && input['command'] != null) {
      body.add(CodeCard(lang: 'bash', code: '\$ ${input['command']}${output.isEmpty ? '' : '\n$output'}'));
    } else if ((tool == 'edit' || tool == 'multiedit') && (input['oldString'] != null || input['newString'] != null)) {
      final diff = (st['metadata'] is Map ? (st['metadata']['diff'] ?? '') : '').toString();
      body.add(DiffCard(
          text: diff.isNotEmpty ? diff : '${_prefix('${input['oldString'] ?? ''}', '- ')}\n${_prefix('${input['newString'] ?? ''}', '+ ')}'));
    } else if (tool == 'write' && input['content'] != null) {
      body.add(CodeCard(lang: '', code: '${input['content']}'));
    } else if (output.isNotEmpty) {
      body.add(CodeCard(lang: '', code: output.length > 4000 ? '${output.substring(0, 4000)}\n...' : output));
    }
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(color: kCream, borderRadius: BorderRadius.circular(12)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          dense: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 10),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          leading: Icon(icon, size: 18, color: color),
          title: Text(tool, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          subtitle: summary.isEmpty
              ? null
              : Text(summary, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11, color: kMuted)),
          trailing: status == 'running' || status == 'pending'
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: kRed))
              : Icon(status == 'error' ? Icons.error_outline : Icons.check_circle_outline, size: 16, color: color),
          children: body,
        ),
      ),
    );
  }

  static String _prefix(String t, String p) => t.split('\n').map((l) => '$p$l').join('\n');
}

class DiffCard extends StatelessWidget {
  final String text;
  const DiffCard({super.key, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(12)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final l in const LineSplitter().convert(text).take(300))
                Text(l,
                    style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: l.startsWith('+') && !l.startsWith('+++')
                            ? const Color(0xFF7EE787)
                            : l.startsWith('-') && !l.startsWith('---')
                                ? const Color(0xFFFF7B72)
                                : const Color(0xFFEDEAE3))),
            ]),
          ),
        ),
      );
}
