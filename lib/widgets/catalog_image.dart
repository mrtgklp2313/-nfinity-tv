import 'package:flutter/material.dart';

import '../services/catalog_image_url.dart';

class CatalogImage extends StatelessWidget {
  const CatalogImage({
    required this.title,
    this.url,
    this.videoUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    super.key,
  });

  final String title;
  final String? url;
  final String? videoUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    Widget placeholder() => Container(
          width: width,
          height: height,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF25233D), Color(0xFF090B14)],
            ),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          child: Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
          ),
        );
    final image = catalogImageUrl(url, videoUrl: videoUrl);
    if (image == null) return placeholder();
    return Image.network(
      image,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : placeholder(),
      errorBuilder: (_, __, ___) => placeholder(),
    );
  }
}
