import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:infinity_tv/services/remote_catalog_service.dart';

void main() {
  const catalog = '''
{
  "items": [
    {
      "title": "Big Buck Bunny",
      "subtitle": "Open movie",
      "url": "https://example.test/bunny.mp4",
      "category": "Film",
      "icon": "animation"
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
      expect(items.single.title, 'Big Buck Bunny');
      expect(items.single.category, 'Film');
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

      expect(items.single.title, 'Big Buck Bunny');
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
