import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:infinity_tv/services/remote_catalog_service.dart';
import 'package:infinity_tv/models/demo_media.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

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
    test('bundled catalog has playable items in every category', () async {
      final source = await rootBundle.loadString('remote/catalog.json');
      final catalog = jsonDecode(source) as Map<String, dynamic>;
      final items = (catalog['items'] as List)
          .map(DemoMedia.fromJson)
          .toList();
      expect(items.map((item) => item.id).toSet().length, items.length);
      for (final category in catalog['categories'] as List) {
        expect(items.where((item) => item.category == category).length,
            greaterThanOrEqualTo(2), reason: '$category');
      }
      final series = items.where((item) =>
          item.category == 'Popüler Diziler' && item.isSeries);
      expect(series.length, greaterThanOrEqualTo(2));
      for (final item in series) {
        final episodes = item.seasons.expand((season) => season.episodes);
        expect(episodes.length, greaterThanOrEqualTo(2));
        expect(episodes.every((episode) => episode.streamUrl.isNotEmpty), isTrue);
      }
    });

    test('loads media from the remote catalog', () async {
      final client = MockClient((request) async {
        expect(request.url.path, endsWith('/remote/catalog.json'));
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

    test('stores valid remote data and uses it when offline', () async {
      String? cache;
      final online = MockClient((_) async => http.Response(catalog, 200));
      final offline = MockClient((_) async => http.Response('', 503));
      addTearDown(online.close);
      addTearDown(offline.close);

      await RemoteCatalogService.loadCatalog(
        client: online,
        saveCachedCatalog: (value) async => cache = value,
      );
      final items = await RemoteCatalogService.loadCatalog(
        client: offline,
        loadCachedCatalog: () async => cache,
        loadLocalCatalog: () async => throw StateError('unexpected fallback'),
      );
      expect(items.single.title, 'Night of the Living Dead');
    });

    test('ignores a corrupt cache and uses the bundled catalog', () async {
      final client = MockClient((_) async => http.Response('', 503));
      addTearDown(client.close);
      final items = await RemoteCatalogService.loadCatalog(
        client: client,
        loadCachedCatalog: () async => 'invalid json',
        loadLocalCatalog: () async => catalog,
      );
      expect(items.single.title, 'Night of the Living Dead');
    });

    test('does not cache an invalid remote response', () async {
      final client = MockClient((_) async => http.Response('{}', 200));
      addTearDown(client.close);
      var saved = false;
      await RemoteCatalogService.loadCatalog(
        client: client,
        loadCachedCatalog: () async => null,
        saveCachedCatalog: (_) async => saved = true,
        loadLocalCatalog: () async => catalog,
      );
      expect(saved, isFalse);
    });
  });
}
