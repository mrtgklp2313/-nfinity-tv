import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/screens/home_screen.dart';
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
    await tester.tap(find.text('Sonra İzle').first);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.text('Saved Catalog Movie'), findsOneWidget);
  });
}
