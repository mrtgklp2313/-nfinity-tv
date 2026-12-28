import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:infinity_tv/screens/home_screen.dart';
import 'package:infinity_tv/services/tmdb_service.dart';
import 'package:infinity_tv/widgets/catalog_image.dart';
import 'package:infinity_tv/widgets/tmdb_category_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows home search and category filters', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pump();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Tümü'), findsOneWidget);
    expect(find.text('Filmler'), findsOneWidget);
    expect(find.text('Diziler'), findsOneWidget);
    expect(find.text('Animasyon'), findsOneWidget);
  });

  testWidgets('settings offers the public privacy policy', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pump();
    await tester.tap(find.byTooltip('Ayarlar'));
    await tester.pump(const Duration(milliseconds: 350));
    final privacyTile = find.widgetWithText(ListTile, 'Gizlilik Politikası');
    await tester.scrollUntilVisible(
      privacyTile,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
    await tester.tap(privacyTile);
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Politikayı web sitesinde aç'), findsOneWidget);
    expect(find.text('Kapat'), findsOneWidget);
  });

  testWidgets('restores non-TMDB saved media in the watch-later tab',
      (tester) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList('home_saved_catalog_media_v1', [
      jsonEncode({
        'id': 'published_movie_1',
        'title': 'Saved Catalog Movie',
        'subtitle': 'A locally saved catalog item',
        'url': 'https://example.test/movie.mp4',
        'category': 'Telifsiz Sinema Klasikleri',
        'icon': 'movie',
        'type': 'movie',
      }),
    ]);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pump();
    await tester.tap(find.widgetWithText(Tab, 'Sonra İzle'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('Saved Catalog Movie'), findsOneWidget);
  });

  testWidgets('TMDB carousel displays cached posters and ratings', (tester) async {
    final client = MockClient((_) async => http.Response(jsonEncode({
          'categories': {
            'now_playing': {
              'pages': [
                {
                  'page': 1,
                  'total_pages': 1,
                  'results': [
                    {
                      'id': 42,
                      'title': 'Cached Movie',
                      'poster_path': '/poster.jpg',
                      'vote_average': 8.5,
                    },
                  ],
                },
              ],
            },
          },
          'trailers': {'movie-42': 'abc123'},
        }), 200));
    addTearDown(client.close);
    final service = TmdbService(client: client);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TmdbCategorySection(
          category: TmdbCategory.homeCategories.first,
          isPrime: false,
          service: service,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump();

    expect(find.text('Cached Movie'), findsWidgets);
    expect(find.text('★ 8.5'), findsOneWidget);
    final image = tester.widget<CatalogImage>(find.byType(CatalogImage).first);
    expect(image.url, contains(Uri.encodeComponent('/poster.jpg')));
    final item =
        (await service.fetchCategory(TmdbCategory.homeCategories.first)).items.single;
    expect(await service.fetchYoutubeTrailer(item), 'abc123');
  });
}
