import 'package:flutter/material.dart';
import 'api.dart';
import 'chat_page.dart';
import 'shared.dart';
import 'files.dart';
import 'theme.dart';

class ArtifactsPage extends StatefulWidget {
  final Session session;
  const ArtifactsPage({super.key, required this.session});
  @override
  State<ArtifactsPage> createState() => _ArtifactsPageState();
}

class _ArtifactsPageState extends State<ArtifactsPage> {
  @override
  void initState() {
    super.initState();
    widget.session.addListener(_r);
  }

  @override
  void dispose() {
    widget.session.removeListener(_r);
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.session.blocks();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
          child: Row(children: [
            Expanded(child: Text('الأعمال', style: serif(28))),
            if (b.isNotEmpty)
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kRed),
                onPressed: () => Files.shareZip(b, name: widget.session.projectName ?? 'nitrocode_project', notes: widget.session.projectName == null ? null : widget.session.system),
                icon: const Icon(Icons.folder_zip_outlined, size: 18),
                label: const Text('تصدير ZIP'),
              ),
          ])),
      Expanded(
        child: b.isEmpty
            ? Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Burst(size: 48),
                const SizedBox(height: 10),
                const Text('الأكواد اللي بيكتبها لك هتظهر هنا', style: TextStyle(color: kMuted)),
              ]))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [for (final x in b.reversed) CodeCard(lang: x.lang, code: x.code)],
              ),
      ),
    ]);
  }
}

class CodePage extends StatelessWidget {
  final Session session;
  const CodePage({super.key, required this.session});
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Align(alignment: Alignment.centerRight, child: Text('وضع الكود', style: serif(28)))),
        Expanded(child: ChatBody(session: session)),
      ]);
}

class ProjectsPage extends StatefulWidget {
  final Session session;
  final VoidCallback onOpen;
  const ProjectsPage({super.key, required this.session, required this.onOpen});
  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  List<Map<String, String>> items = [];

  @override
  void initState() {
    super.initState();
    Store.loadProjects().then((v) {
      if (mounted) setState(() => items = v);
    });
  }

  void _new() {
    final n = TextEditingController();
    final i = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCream,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('مشروع جديد', style: serif(20)),
            TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم')),
            TextField(controller: i, maxLines: 3, decoration: const InputDecoration(labelText: 'تعليمات للمساعد')),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kRed),
              onPressed: () async {
                if (n.text.trim().isEmpty) return;
                items.add({'name': n.text.trim(), 'instructions': i.text.trim()});
                await Store.saveProjects(items);
                if (mounted) setState(() {});
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('إنشاء'),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton(
            backgroundColor: kRed, onPressed: _new, child: const Icon(Icons.add, color: Colors.white)),
        body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 8), child: Text('المشاريع', style: serif(28))),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('ما فيش مشاريع لسه', style: TextStyle(color: kMuted)))
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final p in items)
                        Dismissible(
                          key: ValueKey(p['name']! + (p['instructions'] ?? '')),
                          onDismissed: (_) async {
                            items.remove(p);
                            await Store.saveProjects(items);
                          },
                          child: Card(
                            color: Colors.white,
                            elevation: 0,
                            child: ListTile(
                              leading: const Icon(Icons.folder_outlined, color: kRed),
                              title: Text(p['name']!, style: serif(16)),
                              subtitle: Text(p['instructions'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                              onTap: () {
                                widget.session.openProject(p);
                                widget.onOpen();
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ]),
      );
}
