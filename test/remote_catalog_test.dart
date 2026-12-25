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
  });
}
