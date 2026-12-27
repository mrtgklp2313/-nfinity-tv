import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/screens/admin_screen.dart';
import 'package:infinity_tv/services/admin_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('PIN, media and announcements persist on this device', () async {
    expect(await AdminService.checkPin('1453'), isTrue);
    expect(await AdminService.checkPin('0000'), isFalse);
    await expectLater(AdminService.setPin('123'), throwsFormatException);
    await AdminService.setPin('2468');
    expect(await AdminService.checkPin('1453'), isFalse);
    expect(await AdminService.checkPin('2468'), isTrue);

    const item = AdminMedia(
      title: 'Example',
      category: 'Drama',
      poster: 'https://example.com/poster.jpg',
      url: 'https://example.com/video.mp4',
      description: 'Description',
      isSeries: true,
      featured: true,
    );
    await AdminService.saveMedia([item]);
    final restored = (await AdminService.loadMedia()).single;
    expect(restored.toJson(), item.toJson());
    await AdminService.saveMedia([]);
    expect(await AdminService.loadMedia(), isEmpty);
    await AdminService.saveAnnouncement('Hello');
    expect(await AdminService.loadAnnouncement(), 'Hello');
    await AdminService.saveAnnouncement('');
    expect(await AdminService.loadAnnouncement(), isEmpty);
  });

  testWidgets('PIN prompt rejects wrong PIN and accepts changed PIN', (tester) async {
    await AdminService.setPin('2468');
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) => TextButton(
          onPressed: () async => result = await showAdminPinPrompt(context),
          child: const Text('Open'),
        )),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1453');
    await tester.tap(find.text('Giriş'));
    await tester.pumpAndSettle();
    expect(find.text('Yanlış PIN'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '2468');
    await tester.tap(find.text('Giriş'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('editor adds, edits and deletes media', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AdminScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('İçerik ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Başlık'), 'Film');
    await tester.enterText(find.widgetWithText(TextFormField, 'Kategori'), 'Drama');
    await tester.enterText(find.widgetWithText(TextFormField, 'Yayın / YouTube URL'), 'https://example.com/video.mp4');
    await tester.scrollUntilVisible(find.text('Kaydet'), 200);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect((await AdminService.loadMedia()).single.title, 'Film');
    await tester.tap(find.text('Film'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Başlık'), 'Edited');
    await tester.scrollUntilVisible(find.text('Kaydet'), 200);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect((await AdminService.loadMedia()).single.title, 'Edited');
    await tester.tap(find.byTooltip('Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil').last);
    await tester.pumpAndSettle();
    expect(await AdminService.loadMedia(), isEmpty);
  });
}
