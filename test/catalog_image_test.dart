import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/services/catalog_image_url.dart';
import 'package:infinity_tv/widgets/catalog_image.dart';

void main() {
  test('proxies only TMDB images and uses YouTube thumbnails', () {
    const tmdb = 'https://image.tmdb.org/t/p/w500/a.jpg?x=1&y=2';
    expect(
      catalogImageUrl(tmdb),
      'https://wsrv.nl/?url=${Uri.encodeComponent(tmdb)}&w=500&output=webp',
    );
    expect(catalogImageUrl('https://example.com/image.jpg'),
        'https://example.com/image.jpg');
    expect(
      catalogImageUrl(tmdb, videoUrl: 'https://youtu.be/eRsGyueVLvQ'),
      'https://i.ytimg.com/vi/eRsGyueVLvQ/hqdefault.jpg',
    );
    expect(catalogImageUrl(null), isNull);
  });

  testWidgets('shows the title when artwork is missing or fails', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: SizedBox(
        width: 140,
        height: 200,
        child: CatalogImage(title: 'Offline film'),
      ),
    ));
    expect(find.text('Offline film'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(
      home: SizedBox(
        width: 140,
        height: 200,
        child: CatalogImage(
          title: 'Failed film',
          url: 'https://example.com/missing.jpg',
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Failed film'), findsOneWidget);
  });
}
