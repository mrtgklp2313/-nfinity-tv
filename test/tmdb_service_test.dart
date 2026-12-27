import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:infinity_tv/services/tmdb_service.dart';

void main() {
  group('TmdbService', () {
    test('requests Turkish first-page category data and maps movies', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/3/movie/now_playing');
        expect(request.url.queryParameters['api_key'], 'test-key');
        expect(request.url.queryParameters['language'], 'tr-TR');
        expect(request.url.queryParameters['region'], 'TR');
        expect(request.url.queryParameters['page'], '1');
        return http.Response(
          '''
          {
            "page": 1,
            "total_pages": 2,
            "results": [{
              "id": 42,
              "title": "Film",
              "overview": "Özet",
              "poster_path": "/poster.jpg",
              "release_date": "2025-01-02",
              "vote_average": 8.5
            }]
          }
          ''',
          200,
        );
      });
      addTearDown(client.close);
      final service = TmdbService(client: client, apiKey: 'test-key');

      final page = await service.fetchCategory(
        TmdbCategory.homeCategories.first,
      );

      expect(page.hasMore, isTrue);
      expect(page.items.single.tmdbId, 42);
      expect(page.items.single.title, 'Film');
      expect(page.items.single.voteAverage, 8.5);
      expect(page.items.single.imageUrl, '$tmdbImageBaseUrl/poster.jpg');
    });

    test('maps Turkish television discovery route and query parameters',
        () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/3/discover/tv');
        expect(request.url.queryParameters['with_origin_country'], 'TR');
        expect(request.url.queryParameters['sort_by'], 'popularity.desc');
        expect(request.url.queryParameters['language'], 'tr-TR');
        return http.Response(
          '{"page":1,"total_pages":1,"results":[{"id":7,"name":"Dizi"}]}',
          200,
        );
      });
      addTearDown(client.close);

      final page = await TmdbService(
        client: client,
        apiKey: 'test-key',
      ).fetchCategory(TmdbCategory.homeCategories[3]);

      expect(page.items.single.mediaType, 'tv');
      expect(page.items.single.title, 'Dizi');
    });

    test('uses the official YouTube trailer key', () async {
      final client = MockClient((request) async {
        expect(request.url.queryParameters['language'], 'tr-TR');
        if (request.url.path == '/3/movie/now_playing') {
          return http.Response(
            '{"page":1,"total_pages":1,"results":[{"id":42,"title":"Film"}]}',
            200,
          );
        }
        expect(request.url.path, '/3/movie/42/videos');
        return http.Response(
          '{"results":[{"site":"YouTube","type":"Trailer","key":"abc123"}]}',
          200,
        );
      });
      addTearDown(client.close);
      final service = TmdbService(client: client, apiKey: 'test-key');
      final media = TmdbCategory.homeCategories.first;
      final item = (await service.fetchCategory(media)).items.first;

      expect(await service.fetchYoutubeTrailer(item), 'abc123');
    });

    test('searches movie posters through TMDB search', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/3/search/movie');
        expect(
          request.url.queryParameters['query'],
          'Night of the Living Dead',
        );
        expect(request.url.queryParameters['api_key'], 'test-key');
        expect(request.url.queryParameters['language'], 'tr-TR');
        return http.Response(
          '{"results":[{"id":99,"title":"Night","poster_path":"/night.jpg"}]}',
          200,
        );
      });
      addTearDown(client.close);

      final media = await TmdbService(
        client: client,
        apiKey: 'test-key',
      ).searchMovie('Night of the Living Dead');

      expect(media?.tmdbId, 99);
      expect(media?.posterPath, '/night.jpg');
    });

    test('sends an explicit page number for subsequent category pages',
        () async {
      final client = MockClient((request) async {
        expect(request.url.queryParameters['page'], '2');
        return http.Response(
          '{"page":2,"total_pages":2,"results":[]}',
          200,
        );
      });
      addTearDown(client.close);

      final page = await TmdbService(
        client: client,
        apiKey: 'test-key',
      ).fetchCategory(
        TmdbCategory.homeCategories.first,
        page: 2,
      );

      expect(page.page, 2);
      expect(page.hasMore, isFalse);
    });
  });
}
