import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/models/demo_media.dart';
import 'package:infinity_tv/screens/player_screen.dart';
import 'package:infinity_tv/screens/tmdb_detail_screen.dart';

void main() {
  const first = DemoEpisode(
    number: 1,
    title: 'İlk bölüm',
    streamUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
    durationMinutes: 12,
  );
  const second = DemoEpisode(
    number: 2,
    title: 'İkinci bölüm',
    streamUrl: 'https://www.youtube.com/watch?v=lmnopqrstuv',
    durationMinutes: 14,
  );
  const unavailable = DemoEpisode(
    number: 3,
    title: 'Yakında',
    streamUrl: '',
  );
  const seasons = [
    DemoSeason(number: 1, episodes: [first, unavailable]),
    DemoSeason(number: 2, episodes: [second]),
  ];
  const media = DemoMedia(
    title: 'Dizi',
    subtitle: '',
    url: 'https://www.youtube.com/watch?v=abcdefghijk',
    category: 'Dizi',
    icon: Icons.tv,
    type: 'series',
    seasons: seasons,
  );

  test('parses episodes and rejects non-HTTPS streams', () {
    final json = <String, dynamic>{
      'title': 'Dizi',
      'description': 'Açıklama',
      'stream_url': '',
      'category': 'Dizi',
      'type': 'series',
      'seasons': [
        {
          'number': 1,
          'episodes': [
            {
              'number': 1,
              'title': 'Bölüm',
              'stream_url': 'https://example.test/episode.mp4',
              'duration_minutes': 12,
              'thumbnail': 'https://example.test/episode.jpg',
            },
          ],
        },
      ],
    };
    final parsed = DemoMedia.fromJson(json);
    expect(parsed.isSeries, isTrue);
    expect(parsed.seasons.single.episodes.single.durationMinutes, 12);
    expect(parsed.seasons.single.episodes.single.thumbnail,
        'https://example.test/episode.jpg');
    final episode = ((json['seasons'] as List).single['episodes'] as List).single
        as Map<String, dynamic>;
    episode['stream_url'] = 'http://example.test/episode.mp4';
    expect(() => DemoMedia.fromJson(json), throwsFormatException);
  });

  testWidgets('selects seasons and shows unavailable episodes', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: TmdbDetailScreen(media: media, isPrime: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('1. İlk bölüm'), findsOneWidget);
    expect(find.text('12 dk'), findsOneWidget);
    expect(find.text('Yayın bulunmuyor'), findsOneWidget);
    expect(find.byTooltip('Listeme kaydet'), findsNothing);
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2. Sezon').last);
    await tester.pumpAndSettle();
    expect(find.text('2. İkinci bölüm'), findsOneWidget);
    expect(find.text('1. İlk bölüm'), findsNothing);
  });

  testWidgets('published media detail can update the home watchlist', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    bool? saved;
    await tester.pumpWidget(MaterialApp(
      home: TmdbDetailScreen(
        media: media,
        isPrime: false,
        onSetSaved: (value) async {
          saved = value;
        },
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Listeme kaydet'));
    await tester.pumpAndSettle();
    expect(saved, isTrue);
    expect(find.byTooltip('Listemden çıkar'), findsOneWidget);
  });

  testWidgets('switches episodes without leaving the player', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.pumpWidget(MaterialApp(
      home: PlayerScreen(
        title: 'Dizi',
        streamUrl: first.streamUrl,
        isPrime: false,
        seasons: seasons,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Dizi · 1. İlk bölüm'), findsOneWidget);
    await tester.tap(find.byTooltip('Bölüm seç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2. Sezon · 2. İkinci bölüm'));
    await tester.pumpAndSettle();
    expect(find.text('Dizi · 2. İkinci bölüm'), findsOneWidget);
    expect(find.byType(PlayerScreen), findsOneWidget);
  });

  testWidgets('primary play opens the first playable episode with the menu',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: TmdbDetailScreen(media: media, isPrime: false)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('İzle'));
    await tester.pumpAndSettle();
    expect(find.text('Dizi · 1. İlk bölüm'), findsOneWidget);
    expect(find.byTooltip('Bölüm seç'), findsOneWidget);
  });
}
