import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:infinity_tv/models/demo_media.dart';
import 'package:infinity_tv/services/tmdb_service.dart';
import 'package:infinity_tv/services/saved_media_service.dart';
import 'package:infinity_tv/video/youtube_video_id.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _catalog({
  List<Map<String, dynamic>> results = const [],
  Map<String, dynamic> details = const {},
  Map<String, dynamic> trailers = const {},
}) {
  return {
    'categories': {
      'now_playing': {
        'pages': [
          {'page': 1, 'total_pages': 1, 'results': results},
        ],
      },
    },
    'details': details,
    'trailers': trailers,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('TmdbService', () {
    test('bundled metadata and trailers load offline and survive saving', () async {
      SharedPreferences.setMockInitialValues({});
      final source = await rootBundle.loadString('assets/data/catalog.json');
      final client = MockClient((_) async => http.Response('', 503));
      addTearDown(client.close);
      final service = TmdbService(
        client: client,
        loadBundledCatalog: () async => source,
      );
      final items = <DemoMedia>[];
      for (final category in TmdbCategory.homeCategories) {
        items.addAll((await service.fetchCategory(category)).items);
      }
      final trailers = (jsonDecode(source) as Map<String, dynamic>)['trailers']
          as Map<String, dynamic>;
      expect(items.length, greaterThanOrEqualTo(25));
      expect(trailers, isNotEmpty);
      expect(items.any((item) => item.tmdbId! > 0), isTrue);
      final item = items.firstWhere((item) =>
          trailers['${item.mediaType}-${item.tmdbId}'] is String);
      final trailer = trailers['${item.mediaType}-${item.tmdbId}'] as String;
      expect(youtubeVideoId('https://www.youtube.com/watch?v=$trailer'), trailer);
      expect(item.imageUrl, isNotNull);
      expect(await service.fetchYoutubeTrailer(item), trailer);
      expect(item.isTrailer, isFalse);
      await SavedMediaService.setSaved(item, true);
      final restored = (await SavedMediaService.load()).single;
      expect(restored.url, item.url);
      expect(restored.imageUrl, item.imageUrl);
      expect(await service.fetchYoutubeTrailer(restored), trailer);
    });

    test('direct trailer URLs remain playable after saving', () async {
      SharedPreferences.setMockInitialValues({});
      final client = MockClient((_) async => http.Response(jsonEncode(_catalog(
            results: [
              {
                'id': 42,
                'title': 'Trailer',
                'video_url': 'https://www.youtube.com/watch?v=WhWc3b3KhnY',
                'is_trailer': true,
              },
            ],
          )), 200));
      addTearDown(client.close);
      final service = TmdbService(client: client);
      final item =
          (await service.fetchCategory(TmdbCategory.homeCategories.first)).items.single;
      await SavedMediaService.setSaved(item, true);
      final restored = (await SavedMediaService.load()).single;
      expect(restored.isTrailer, isTrue);
      expect(restored.url, item.url);
      expect(restored.imageUrl,
          'https://i.ytimg.com/vi/WhWc3b3KhnY/hqdefault.jpg');
      expect(await service.fetchYoutubeTrailer(restored), 'WhWc3b3KhnY');
    });

    test('loads the raw GitHub cache and maps catalog movies', () async {
      final catalog = _catalog(
        results: [
          {
            'id': 42,
            'title': 'Film',
            'overview': 'Özet',
            'poster_path': '/poster.jpg',
            'release_date': '2025-01-02',
            'vote_average': 8.5,
          },
        ],
      );
      final client = MockClient((request) async {
        expect(request.url, Uri.parse(tmdbCatalogUrl));
        expect(request.url.host, 'raw.githubusercontent.com');
        expect(request.url.host, isNot('api.themoviedb.org'));
        return http.Response(jsonEncode(catalog), 200);
      });
      addTearDown(client.close);

      final page = await TmdbService(client: client).fetchCategory(
        TmdbCategory.homeCategories.first,
      );

      expect(page.hasMore, isFalse);
      expect(page.items.single.tmdbId, 42);
      expect(page.items.single.title, 'Film');
      expect(page.items.single.voteAverage, 8.5);
      expect(
        page.items.single.imageUrl,
        'https://wsrv.nl/?url=${Uri.encodeComponent('$tmdbImageBaseUrl/poster.jpg')}&w=500&output=webp',
      );
    });

    test('includes Turkish and English discovery category contracts', () {
      expect(TmdbCategory.turkishShowcase.map((category) => category.title), [
        'Popüler Türk Dizileri',
        'Türk Sineması Seçkisi',
        "Türkiye'de Vizyondakiler & Yakında",
      ]);
      final local = TmdbCategory.homeCategories
          .singleWhere((category) => category.id == 'local_movies');
      final foreign = TmdbCategory.homeCategories
          .singleWhere((category) => category.id == 'foreign_movies');

      expect(local.path, '/discover/movie');
      expect(local.parameters['with_origin_country'], 'TR');
      expect(foreign.path, '/discover/movie');
      expect(foreign.parameters['with_original_language'], 'en');
      final topRated = TmdbCategory.homeCategories
          .singleWhere((category) => category.id == 'top_rated_turkish_movies');
      expect(topRated.parameters, {
        'with_origin_country': 'TR',
        'vote_count.gte': '50',
        'sort_by': 'vote_average.desc',
      });
    });

    test('combines showcase sources without duplicates and handles missing sources',
        () async {
      final catalog = _catalog(results: [
        {'id': 1, 'title': 'Vizyonda'},
      ]);
      final categories = catalog['categories'] as Map<String, dynamic>;
      categories['upcoming'] = {
        'pages': [
          {'page': 1, 'results': [
            {'id': 1, 'title': 'Vizyonda'},
            {'id': 2, 'title': 'Yakında'},
          ]},
        ],
      };
      categories['local_movies'] = {
        'pages': [
          {'page': 1, 'results': [
            {'id': 3, 'title': 'Türk Filmi'},
          ]},
        ],
      };
      final client =
          MockClient((_) async =>
              http.Response.bytes(utf8.encode(jsonEncode(catalog)), 200,
                  headers: {'content-type': 'application/json; charset=utf-8'}));
      addTearDown(client.close);
      final service = TmdbService(client: client);

      final releases = await service.fetchCategory(TmdbCategory.turkishShowcase[2]);
      expect(releases.items.map((item) => item.title), ['Vizyonda', 'Yakında']);
      expect(releases.hasMore, isFalse);
      expect((await service.fetchCategory(TmdbCategory.turkishShowcase[1]))
          .items.single.title, 'Türk Filmi');
      expect((await service.fetchCategory(TmdbCategory.turkishShowcase[2], page: 2))
          .items, isEmpty);
    });

    test('derives missing genre categories from cached movies only', () async {
      final catalog = _catalog(results: [
        {'id': 42, 'title': 'Action', 'genre_ids': [28], 'vote_average': 8.5},
        {'id': 43, 'title': 'Other', 'genre_ids': [16]},
      ]);
      (catalog['categories'] as Map<String, dynamic>)['popular_movies'] = {
        'pages': [
          {
            'page': 1,
            'results': [
              {'id': 42, 'title': 'Action', 'genre_ids': [28]},
              {'id': 44, 'title': 'Another', 'genre_ids': [28]},
            ],
          },
        ],
      };
      final client =
          MockClient((_) async => http.Response(jsonEncode(catalog), 200));
      addTearDown(client.close);
      final service = TmdbService(client: client);
      const category = TmdbCategory(
        id: 'action_movies',
        title: 'Aksiyon',
        path: '/discover/movie',
        parameters: {'with_genres': '28'},
      );

      final page = await service.fetchCategory(category);
      expect(page.items.map((item) => item.title), ['Action', 'Another']);
      expect(page.items.first.voteAverage, 8.5);
      expect(page.hasMore, isFalse);
      expect((await service.fetchCategory(category, page: 2)).items, isEmpty);
    });

    test('falls back to a bundled empty page for malformed or empty cache',
        () async {
      for (final remoteBody in ['{"categories":{}}', jsonEncode(_catalog())]) {
        var remoteRequests = 0;
        var bundledLoads = 0;
        final client = MockClient((_) async {
          remoteRequests++;
          return http.Response(remoteBody, 200);
        });
        addTearDown(client.close);
        final service = TmdbService(
          client: client,
          loadBundledCatalog: () async {
            bundledLoads++;
            return jsonEncode(_catalog());
          },
        );

        final page = await service.fetchCategory(
          TmdbCategory.homeCategories.first,
        );

        expect(page.items, isEmpty);
        expect(page.page, 1);
        expect(page.totalPages, 1);
        expect(remoteRequests, 1);
        expect(bundledLoads, 1);
      }
    });

    test('uses cached details and only official YouTube trailer key', () async {
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return http.Response(
          jsonEncode(
            _catalog(
              results: [
                {'id': 42, 'title': 'Film', 'overview': 'Özet'},
              ],
              details: {
                'movie-42': {
                  'id': 42,
                  'title': 'Film (cached)',
                  'overview': 'Açıklama',
                  'vote_average': 8.0,
                  'backdrop_path': '/backdrop.jpg',
                  'credits': {'cast': [{'name': 'Oyuncu'}]},
                },
              },
              trailers: {'movie-42': 'abc123'},
            ),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      addTearDown(client.close);
      final service = TmdbService(client: client);
      final item = (await service.fetchCategory(
        TmdbCategory.homeCategories.first,
      ))
          .items
          .single;

      final details = await service.fetchDetails(item);
      expect(details.title, 'Film (cached)');
      expect(details.description, 'Açıklama');
      expect(details.backdropPath, '/backdrop.jpg');
      expect(details.cast, ['Oyuncu']);
      expect(await service.fetchYoutubeTrailer(item), 'abc123');
      expect(requests, 1);
    });

    test('searches cached movie results without a TMDB search request',
        () async {
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return http.Response(
          jsonEncode(
            _catalog(
              results: [
                {
                  'id': 99,
                  'title': 'Night of the Living Dead',
                  'poster_path': '/night.jpg',
                },
              ],
            ),
          ),
          200,
        );
      });
      addTearDown(client.close);
      final service = TmdbService(client: client);

      final media = await service.searchMovie('Night of the Living Dead');

      expect(media?.tmdbId, 99);
      expect(media?.posterPath, '/night.jpg');
      expect(requests, 1);
      expect(await service.searchMovie('not cached'), isNull);
      expect(requests, 1);
    });

    test('searches and deduplicates cached movies and series', () async {
      final catalog = _catalog(results: [
        {'id': 42, 'title': 'Ortak Film'},
        {'id': 42, 'title': 'Ortak Film'},
      ]);
      (catalog['categories'] as Map<String, dynamic>)['popular_tv'] = {
        'pages': [
          {
            'page': 1,
            'total_pages': 1,
            'results': [
              {'id': 42, 'name': 'Ortak Dizi', 'first_air_date': '2020-01-01'},
            ],
          },
        ],
      };
      final client =
          MockClient((_) async => http.Response(jsonEncode(catalog), 200));
      addTearDown(client.close);
      final service = TmdbService(client: client);

      final matches = await service.searchCatalog(' ortak ');
      expect(matches.map((item) => item.mediaType), ['movie', 'tv']);
      expect(matches.last.year, 2020);
      expect(await service.searchCatalog('bulunamadı'), isEmpty);
      expect(await service.searchCatalog('  '), isEmpty);
    });

    test('a cache network failure still loads the bundled catalog', () async {
      final client = MockClient((_) async => http.Response('', 503));
      addTearDown(client.close);

      final media = await TmdbService(
        client: client,
        loadBundledCatalog: () async => jsonEncode(
          _catalog(
            results: [
              {'id': 7, 'title': 'Offline film'},
            ],
          ),
        ),
      ).fetchCategory(TmdbCategory.homeCategories.first);

      expect(media.items.single.title, 'Offline film');
    });
  });
}
