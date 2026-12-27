import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/screens/pairing_screen.dart';

void main() {
  testWidgets('pairing screen explains that connection is unavailable',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: PairingScreen()),
    );

    expect(find.text('Bağlantı şu anda kullanılamıyor'), findsOneWidget);
    expect(find.textContaining('sunucu bulunmuyor'), findsOneWidget);
    expect(find.textContaining('senkronize edilmez'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
