import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/models/demo_media.dart';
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
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(find.text('Kaydet'));
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect((await AdminService.loadMedia()).single.title, 'Film');
    await tester.tap(find.text('Film'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Başlık'), 'Edited');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(find.text('Kaydet'));
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect((await AdminService.loadMedia()).single.title, 'Edited');
    await tester.tap(find.byTooltip('Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil').last);
    await tester.pumpAndSettle();
    expect(await AdminService.loadMedia(), isEmpty);
  });

  test('series persists and export preserves catalog entries and metadata', () async {
    const episode = AdminEpisode(
      number: 1,
      title: 'Pilot',
      streamUrl: 'https://example.com/episode.mp4',
      thumbnail: 'https://example.com/episode.jpg',
      durationMinutes: 42,
    );
    const series = AdminMedia(
      id: 'admin_test',
      title: 'Series',
      category: 'Drama',
      poster: 'https://example.com/poster.jpg',
      url: 'https://example.com/episode.mp4',
      description: 'Description',
      isSeries: true,
      featured: true,
      seasons: [AdminSeason(number: 1, title: 'First', episodes: [episode])],
    );
    await AdminService.saveMedia([series]);
    final restored = (await AdminService.loadMedia()).single;
    expect(restored.toJson(), series.toJson());
    expect(restored.withoutFeatured().seasons.single.episodes.single.durationMinutes, 42);

    const base = '''{
      "version": 7,
      "categories": ["Existing"],
      "items": [
        {"id": "existing", "custom": {"kept": true}},
        {"id": "admin_test", "year": 2020, "custom": "keep",
         "seasons": [{"number": 1, "extra": 1,
           "episodes": [{"number": 1, "extra": 2}]}]}
      ]
    }''';
    final result = jsonDecode(AdminService.exportCatalog(base, [restored])) as Map<String, dynamic>;
    expect(result['version'], 7);
    expect(result['categories'], ['Existing', 'Drama']);
    final items = result['items'] as List;
    expect(items.first, {'id': 'existing', 'custom': {'kept': true}});
    final exported = items.last as Map<String, dynamic>;
    expect(exported['year'], 2020);
    expect(exported['custom'], 'keep');
    final season = (exported['seasons'] as List).single;
    expect(season['extra'], 1);
    expect(season['episodes'].single['extra'], 2);
    expect(season['episodes'].single['duration_minutes'], 42);
    expect(DemoMedia.fromJson(exported).streamUrl, series.url);
    expect(
      jsonDecode(AdminService.exportCatalog(jsonEncode(result), [restored]))['items'],
      hasLength(2),
    );
    expect(() => AdminService.exportCatalog('{"items":{}}', [restored]), throwsFormatException);
  });

  testWidgets('series editor requires episodes and stores their stream details', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AdminScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('İçerik ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Başlık'), 'Series');
    await tester.enterText(find.widgetWithText(TextFormField, 'Kategori'), 'Drama');
    await tester.enterText(find.widgetWithText(TextFormField, 'Yayın / YouTube URL'), 'https://example.com/show.mp4');
    await tester.ensureVisible(find.text('Dizi'));
    await tester.tap(find.text('Dizi'));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(find.text('Kaydet'));
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dizi için en az bir sezon'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.ensureVisible(find.text('Sezon ekle'));
    await tester.tap(find.text('Sezon ekle'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(TextFormField, 'Sezon numarası'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Sezon numarası'), '1');
    await tester.ensureVisible(find.text('Bölüm ekle'));
    await tester.tap(find.text('Bölüm ekle'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(TextFormField, 'Bölüm numarası'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Bölüm numarası'), '1');
    await tester.ensureVisible(find.widgetWithText(TextFormField, 'Bölüm adı'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Bölüm adı'), 'Pilot');
    await tester.ensureVisible(find.widgetWithText(TextFormField, 'Bölüm yayın URL'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Bölüm yayın URL'), 'https://example.com/pilot.mp4');
    await tester.ensureVisible(find.widgetWithText(TextFormField, 'Süre dakika (isteğe bağlı)'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Süre dakika (isteğe bağlı)'), '42');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(find.text('Kaydet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final episode = (await AdminService.loadMedia()).single.seasons.single.episodes.single;
    expect(episode.streamUrl, 'https://example.com/pilot.mp4');
    expect(episode.durationMinutes, 42);
  });
}
