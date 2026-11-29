import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nitrocode_ai/main.dart';

void main() {
  interactions();
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final t in ['الأعمال', 'كود', 'المشاريع', 'محادثة', 'سيرفر']) {
    testWidgets('tab $t builds without errors', (tester) async {
      await tester.pumpWidget(const NitroApp());
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      await tester.tap(find.text(t));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  }
}

void interactions() {
  testWidgets('chat: type, add sheet, settings page', (tester) async {
    await tester.pumpWidget(const NitroApp());
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).last, 'hello');
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('الإعدادات والمفاتيح'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('server: form input and connect error', (tester) async {
    await tester.pumpWidget(const NitroApp());
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.tap(find.text('سيرفر'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).at(2), 'secret');
    await tester.tap(find.text('اتصال'));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('projects: new project sheet', (tester) async {
    await tester.pumpWidget(const NitroApp());
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.tap(find.text('المشاريع'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    final add = find.byIcon(Icons.add);
    if (add.evaluate().isNotEmpty) {
      await tester.tap(add.first);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
    }
    expect(tester.takeException(), isNull);
  });
}
