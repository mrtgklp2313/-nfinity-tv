import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:infinity_tv/models/demo_media.dart';
import 'package:infinity_tv/services/tmdb_service.dart';

const catalog = '''
{
  "items": [{
    "title": "Classic", "description": "A classic",
    "stream_url": "https://example.test/video.mp4",
    "type": "movie", "category": "Classics"
  }],
  "tmdb": {
    "categories": {
      "now_playing": [
        {"page": 1, "total_pages": 2, "results": [
          {"id": 42, "title": "Film", "overview": "Özet",
           "poster_path": "/poster.jpg", "release_date": "2025-01-02",
           "vote_average": 8.5}
        ]},
        {"page": 2, "total_pages": 2, "results": [
          {"id": 43, "title": "Film 2"}
        ]}
      ],
      "turkish_tv": [
        {"page": 1, "total_pages": 1, "results": [
          {"id": 7, "name": "Dizi"}
        ]}
      ]
    },
    "details": {
      "movie-42": {"title": "Film detay", "overview": "Detay",
                   "youtube_trailer": "abc_1234567"},
      "tv-7": {"name": "Dizi detay", "youtube_trailer": null}
    },
    "search": {
      "classic": {"id": 99, "title": "Classic", "poster_path": "/night.jpg"}
    }
  }
}
''';

void main() {
  group('TmdbService cached catalog', () {
    late MockClient client;
    late TmdbService service;

    setUp(() {
      client = MockClient((request) async {
        expect(request.url.host, 'raw.githubusercontent.com');
        expect(request.url.path, endsWith('/assets/data/catalog.json'));
        return http.Response(catalog, 200);
      });
      service = TmdbService(client: client, apiKey: 'ignored');
    });

    tearDown(() {
      service.close();
      client.close();
    });

    test('maps cached pages and limits pagination to cached pages', () async {
      final first = await service.fetchCategory(TmdbCategory.homeCategories[0]);
      final second = await service.fetchCategory(
        TmdbCategory.homeCategories[0], page: 2,
      );
      final missing = await service.fetchCategory(
        TmdbCategory.homeCategories[0], page: 3,
      );
      expect(first.hasMore, isTrue);
      expect(first.items.single.tmdbId, 42);
      expect(first.items.single.imageUrl, '$tmdbImageBaseUrl/poster.jpg');
      expect(second.items.single.title, 'Film 2');
      expect(second.hasMore, isFalse);
      expect(missing.items, isEmpty);
      expect(missing.hasMore, isFalse);
      final tv = await service.fetchCategory(TmdbCategory.homeCategories[3]);
      expect(tv.items.single.mediaType, 'tv');
      expect(tv.items.single.title, 'Dizi');
    });

    test('resolves details and trailer for restored saved media by ID', () async {
      const saved = DemoMedia(
        title: 'Film', subtitle: '', url: '', category: '',
        icon: Icons.movie, isTmdb: true, tmdbId: 42, mediaType: 'movie',
        year: 2025,
      );
      final detail = await service.fetchDetails(saved);
      expect(detail.title, 'Film detay');
      expect(detail.description, 'Detay');
      expect(detail.year, 2025);
      expect(await service.fetchYoutubeTrailer(saved), 'abc_1234567');
      const tv = DemoMedia(
        title: 'Dizi', subtitle: '', url: '', category: '',
        icon: Icons.tv, isTmdb: true, tmdbId: 7, mediaType: 'tv',
      );
      expect((await service.fetchDetails(tv)).title, 'Dizi detay');
      expect(await service.fetchYoutubeTrailer(tv), isNull);
    });

    test('returns original media when saved item is no longer cached', () async {
      const saved = DemoMedia(
        title: 'Old', subtitle: '', url: '', category: '',
        icon: Icons.movie, isTmdb: true, tmdbId: 100, mediaType: 'movie',
      );
      expect(await service.fetchDetails(saved), same(saved));
      expect(await service.fetchYoutubeTrailer(saved), isNull);
    });

    test('searches only the cached poster index', () async {
      expect((await service.searchMovie(' Classic '))?.posterPath, '/night.jpg');
      expect(await service.searchMovie('missing'), isNull);
    });

    test('does not pin an obsolete catalog in a service instance', () async {
      var requests = 0;
      final changing = MockClient((_) async {
        requests++;
        return http.Response(
          requests == 1 ? catalog : catalog.replaceFirst('"Film"', '"Updated"'),
          200,
        );
      });
      addTearDown(changing.close);
      final refreshing = TmdbService(client: changing);
      expect(
        (await refreshing.fetchCategory(TmdbCategory.homeCategories[0]))
            .items.single.title,
        'Film',
      );
      expect(
        (await refreshing.fetchCategory(TmdbCategory.homeCategories[0]))
            .items.single.title,
        'Updated',
      );
    });

    test('uses bundled data after remote failure', () async {
      final offline = MockClient((_) async => http.Response('', 503));
      addTearDown(offline.close);
      final fallback = TmdbService(
        client: offline, loadLocalCatalog: () async => catalog,
      );
      final page = await fallback.fetchCategory(TmdbCategory.homeCategories[0]);
      expect(page.items.single.tmdbId, 42);
    });
  });
}
