import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'theme.dart';
import 'chat_page.dart';
import 'lists_pages.dart';
import 'shared.dart';
import 'config.dart';
import 'server_page.dart';

void main() {
  // Show the error text instead of Flutter's grey box in release builds.
  ErrorWidget.builder = (d) => Container(
        color: const Color(0xFFFFF0F0),
        padding: const EdgeInsets.all(8),
        child: SingleChildScrollView(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text('⚠️ ${d.exceptionAsString()}',
                style: const TextStyle(color: Color(0xFFB00020), fontSize: 11)),
          ),
        ),
      );
  runApp(const NitroApp());
}

class NitroApp extends StatelessWidget {
  const NitroApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'NitroCode AI',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Shell(),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 3;
  final session = Session();
  final codeSession = Session(key: 'code', system: kCodePrompt);

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      ArtifactsPage(session: session),
      CodePage(session: codeSession),
      ProjectsPage(session: session, onOpen: () => setState(() => tab = 3)),
      ChatPage(session: session),
      const ServerPage(),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: tab, children: pages)),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 64,
          decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(32)),
          child: Row(children: [
            _tab(0, Icons.layers_outlined, 'الأعمال'),
            _tab(1, Icons.code, 'كود'),
            _tab(2, Icons.folder_open, 'المشاريع'),
            _tab(3, Icons.chat_bubble_outline, 'محادثة'),
            _tab(4, Icons.dns_outlined, 'سيرفر'),
          ]),
        ),
      ),
    );
  }

  Widget _tab(int i, IconData ic, String label) {
    final on = tab == i;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(32),
        onTap: () {
          setState(() => tab = i);
          if (i == 0 || i == 1) session.notify();
        },
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ic, color: on ? kRed : kInk, size: 22),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: on ? kRed : kInk, fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
        ]),
      ),
    );
  }
}
