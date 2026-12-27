import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:infinity_tv/services/remote_catalog_service.dart';

void main() {
  const catalog = '''
{
  "categories": ["Bilim Kurgu & Korku", "Telifsiz Sinema Klasikleri"],
  "items": [
    {
      "id": "pd_001",
      "title": "Night of the Living Dead",
      "description": "Public-domain classic.",
      "poster": "https://example.test/poster.jpg",
      "stream_url": "https://example.test/night.mp4",
      "type": "movie",
      "category": "Telifsiz Sinema Klasikleri",
      "year": 1968,
      "is_prime": false,
      "is_trailer": false
    }
  ]
}
''';

  group('RemoteCatalogService', () {
    test('loads media from the remote catalog', () async {
      final client = MockClient((request) async {
        expect(request.url.path, endsWith('/assets/data/catalog.json'));
        return http.Response(catalog, 200);
      });
      addTearDown(client.close);

      final items = await RemoteCatalogService.loadCatalog(client: client);

      expect(items, hasLength(1));
      expect(items.single.title, 'Night of the Living Dead');
      expect(items.single.category, 'Telifsiz Sinema Klasikleri');
      expect(items.single.year, 1968);
      expect(items.single.streamUrl, 'https://example.test/night.mp4');
    });

    test('uses the bundled catalog when the remote request fails', () async {
      final client = MockClient(
        (_) async => http.Response('unavailable', 503),
      );
      addTearDown(client.close);

      final items = await RemoteCatalogService.loadCatalog(
        client: client,
        loadLocalCatalog: () async => catalog,
      );

      expect(items.single.title, 'Night of the Living Dead');
    });

    test('falls back when the optional TMDB cache has an invalid shape', () async {
      final client = MockClient((_) async => http.Response(
        catalog.replaceFirst('"categories": [', '"tmdb": [], "categories": ['),
        200,
      ));
      addTearDown(client.close);

      final items = await RemoteCatalogService.loadCatalog(
        client: client,
        loadLocalCatalog: () async => catalog,
      );
      expect(items.single.title, 'Night of the Living Dead');
    });

    test('reports remote and fallback errors when both fail', () async {
      final client = MockClient(
        (_) async => http.Response('unavailable', 503),
      );
      addTearDown(client.close);

      await expectLater(
        RemoteCatalogService.loadCatalog(
          client: client,
          loadLocalCatalog: () async => 'invalid json',
        ),
        throwsA(isA<CatalogLoadException>()),
      );
    });
  });

  test('returns bundled cache immediately and coalesces remote refresh', () async {
    final remote = Completer<Map<String, dynamic>>();
    var requests = 0;
    final bundled = <String, dynamic>{
      'tmdb': {
        'categories': {
          'now_playing': [
            {'page': 1, 'results': [{'id': 42, 'title': 'Film'}]},
          ],
        },
      },
    };
    final cache = CachedTmdbCatalog(
      loadLocal: () async => bundled,
      loadRemote: () {
        requests++;
        return remote.future;
      },
    );
    expect(await cache.load(waitForTmdb: true), same(bundled));
    expect(await cache.load(), same(bundled));
    expect(requests, 1);
    remote.complete(<String, dynamic>{'items': []});
    await Future<void>.delayed(Duration.zero);
    expect(await cache.load(), same(bundled));
  });

  test('uses a successfully refreshed cache on the next load', () async {
    final remote = Completer<Map<String, dynamic>>();
    final updated = <String, dynamic>{
      'tmdb': {
        'categories': {
          'now_playing': [
            {'page': 1, 'results': [{'id': 42, 'title': 'Updated'}]},
          ],
        },
      },
    };
    final cache = CachedTmdbCatalog(
      loadLocal: () async => <String, dynamic>{},
      loadRemote: () => remote.future,
    );
    expect(await cache.load(), isEmpty);
    remote.complete(updated);
    await Future<void>.delayed(Duration.zero);
    expect(await cache.load(), same(updated));
  });

  test('waits for remote TMDB data only when the bundled cache is empty',
      () async {
    final remote = Completer<Map<String, dynamic>>();
    final bundled = <String, dynamic>{'items': ['curated']};
    final updated = <String, dynamic>{
      'tmdb': {
        'categories': {
          'now_playing': [
            {'page': 1, 'results': [{'id': 42, 'title': 'Film'}]},
          ],
        },
      },
    };
    var requests = 0;
    final cache = CachedTmdbCatalog(
      loadLocal: () async => bundled,
      loadRemote: () {
        requests++;
        return remote.future;
      },
    );
    expect(await cache.load(), same(bundled));
    var completed = false;
    final categoryLoad = cache.load(waitForTmdb: true).then((value) {
      completed = true;
      return value;
    });
    await Future<void>.delayed(Duration.zero);
    expect(completed, isFalse);
    expect(requests, 1);
    remote.complete(updated);
    expect(await categoryLoad, same(updated));
    expect(await cache.load(waitForTmdb: true), same(updated));
    expect(requests, 1);
  });

  test('returns the empty bundled cache when the initial refresh fails', () async {
    final bundled = <String, dynamic>{'items': ['curated']};
    final cache = CachedTmdbCatalog(
      loadLocal: () async => bundled,
      loadRemote: () async => throw Exception('offline'),
    );
    expect(await cache.load(waitForTmdb: true), same(bundled));
  });
}
