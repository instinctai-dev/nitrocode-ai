import 'package:flutter/material.dart';
import 'api.dart';
import 'keys.dart';
import 'theme.dart';

class KeysPage extends StatefulWidget {
  const KeysPage({super.key});
  @override
  State<KeysPage> createState() => _KeysPageState();
}

class _KeysPageState extends State<KeysPage> {
  final counts = <String, int>{};
  final proxy = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    for (final p in kProviders) {
      counts[p.id] = (await KeyStore.keys(p.id)).length;
    }
    proxy.text = await Api.proxyUrl();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
              backgroundColor: kCream,
              title: Text('الإعدادات والمفاتيح', style: serif(18))),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            const Text(
                'المفاتيح بتتخزن مشفرة على جهازك بس. تقدر تضيف أكتر من مفتاح لكل مزود، والتطبيق بيبدل بينهم ولو واحد فشل بيجرب اللي بعده. لو مفيش مفاتيح بيستخدم السيرفر الافتراضي.',
                style: TextStyle(color: kMuted, height: 1.5)),
            const SizedBox(height: 12),
            for (final p in kProviders)
              Card(
                color: Colors.white,
                elevation: 0,
                child: ListTile(
                  leading: const Icon(Icons.vpn_key_outlined, color: kRed),
                  title: Text(p.name, style: serif(15)),
                  subtitle: Text('${counts[p.id] ?? 0} مفتاح  •  ${p.hint}',
                      textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () async {
                    await Navigator.push(context,
                        MaterialPageRoute(builder: (_) => ProviderPage(p: p)));
                    _load();
                  },
                ),
              ),
            const SizedBox(height: 12),
            const Text('رابط السيرفر الافتراضي', style: TextStyle(color: kMuted)),
            TextField(controller: proxy, textDirection: TextDirection.ltr),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kRed),
              onPressed: () async {
                await Api.setProxy(proxy.text);
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('تم الحفظ')));
                }
              },
              child: const Text('حفظ الرابط'),
            ),
          ]),
        ),
      );
}

class ProviderPage extends StatefulWidget {
  final Provider p;
  const ProviderPage({super.key, required this.p});
  @override
  State<ProviderPage> createState() => _ProviderPageState();
}

class _ProviderPageState extends State<ProviderPage> {
  List<String> keys = [];
  final model = TextEditingController();
  final base = TextEditingController();
  final add = TextEditingController();

  @override
  void initState() {
    super.initState();
    () async {
      keys = await KeyStore.keys(widget.p.id);
      model.text = await KeyStore.model(widget.p.id) ?? widget.p.model;
      base.text = await KeyStore.base(widget.p.id) ?? widget.p.base;
      if (mounted) setState(() {});
    }();
  }

  String _mask(String k) =>
      k.length <= 8 ? '••••' : '${k.substring(0, 4)}••••${k.substring(k.length - 4)}';

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(backgroundColor: kCream, title: Text(widget.p.name, style: serif(18))),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (widget.p.id == 'custom') ...[
              const Text('Base URL (مثال: https://host/v1)', style: TextStyle(color: kMuted)),
              TextField(controller: base, textDirection: TextDirection.ltr),
              const SizedBox(height: 8),
            ],
            const Text('الموديل', style: TextStyle(color: kMuted)),
            TextField(controller: model, textDirection: TextDirection.ltr),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kInk),
              onPressed: () async {
                await KeyStore.setModel(widget.p.id, model.text.trim());
                if (widget.p.id == 'custom') await KeyStore.setBase('custom', base.text.trim());
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحفظ')));
                }
              },
              child: const Text('حفظ الموديل'),
            ),
            const Divider(height: 32),
            Text('المفاتيح (${keys.length})', style: serif(16)),
            for (var i = 0; i < keys.length; i++)
              ListTile(
                title: Text(_mask(keys[i]), textDirection: TextDirection.ltr, textAlign: TextAlign.right),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    keys.removeAt(i);
                    await KeyStore.setKeys(widget.p.id, keys);
                    setState(() {});
                  },
                ),
              ),
            TextField(
              controller: add,
              obscureText: true,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'الصق مفتاح جديد'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kRed),
              onPressed: () async {
                final k = add.text.trim();
                if (k.isEmpty || keys.contains(k)) return;
                keys.add(k);
                await KeyStore.setKeys(widget.p.id, keys);
                add.clear();
                setState(() {});
              },
              child: const Text('إضافة مفتاح'),
            ),
          ]),
        ),
      );
}
