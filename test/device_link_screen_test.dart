import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/screens/device_link_screen.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const storageKey = 'device_link_mock_v1';

  Future<void> openScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: DeviceLinkScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
  }

  testWidgets('creates and restores a local code and simulated status',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await openScreen(tester);

    final prefs = await SharedPreferences.getInstance();
    var saved = jsonDecode(prefs.getString(storageKey)!) as Map<String, dynamic>;
    final code = saved['code'] as String;
    expect(code, matches(RegExp(r'^\d{6}$')));
    expect(find.text(code), findsOneWidget);
    expect(tester.widget<QrImageView>(find.byType(QrImageView)).semanticsLabel,
        'Demo kodu: $code');

    await tester.ensureVisible(find.text('Masaüstü'));
    await tester.tap(find.text('Masaüstü'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Yerel eşleştirmeyi simüle et'));
    await tester.tap(find.text('Yerel eşleştirmeyi simüle et'));
    await tester.pumpAndSettle();

    saved = jsonDecode(prefs.getString(storageKey)!) as Map<String, dynamic>;
    expect(saved['target'], 'desktop');
    expect(saved['simulated'], isTrue);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await openScreen(tester);
    expect(find.text(code), findsOneWidget);
    expect(
      find.text('Yerel demo durumu: Masaüstü seçildi (gerçek bağlantı yok).'),
      findsOneWidget,
    );
  });

  testWidgets('reset changes code and clears simulation', (tester) async {
    SharedPreferences.setMockInitialValues({
      storageKey: jsonEncode({
        'code': '000001',
        'target': 'tv',
        'simulated': true,
      }),
    });
    await openScreen(tester);
    await tester.scrollUntilVisible(
      find.text('Demoyu sıfırla ve yeni kod oluştur'),
      200,
      scrollable: find.byType(Scrollable),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demoyu sıfırla ve yeni kod oluştur'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(storageKey)!) as Map<String, dynamic>;
    expect(saved['code'], isNot('000001'));
    expect(saved['code'], matches(RegExp(r'^\d{6}$')));
    expect(saved['simulated'], isFalse);
    await tester.drag(find.byType(ListView), const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(find.text(saved['code'] as String), findsOneWidget);
    expect(
      tester.widget<QrImageView>(find.byType(QrImageView)).semanticsLabel,
      'Demo kodu: ${saved['code']}',
    );
  });

  testWidgets('invalid stored state is replaced with a fresh mock', (tester) async {
    SharedPreferences.setMockInitialValues({storageKey: '{"code":"123"}'});
    await openScreen(tester);

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(storageKey)!) as Map<String, dynamic>;
    expect(saved['code'], matches(RegExp(r'^\d{6}$')));
    expect(saved['simulated'], isFalse);
    expect(find.text('Yerel demo durumu: henüz simüle edilmedi.'), findsOneWidget);
  });
}
