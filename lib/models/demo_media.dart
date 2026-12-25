import 'package:flutter/material.dart';

class DemoMedia {
  const DemoMedia({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.category,
    required this.icon,
  });

  factory DemoMedia.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Katalog öğesi bir JSON nesnesi olmalı.');
    }

    final title = value['title'];
    final subtitle = value['subtitle'];
    final url = value['url'];
    final category = value['category'];
    final iconName = value['icon'];
    if (title is! String ||
        title.trim().isEmpty ||
        subtitle is! String ||
        url is! String ||
        category is! String ||
        iconName is! String) {
      throw const FormatException('Katalog öğesinin alanları geçersiz.');
    }

    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('Katalog video adresi HTTPS olmalı.');
    }

    return DemoMedia(
      title: title.trim(),
      subtitle: subtitle.trim(),
      url: url,
      category: category.trim(),
      icon: switch (iconName) {
        'science' => Icons.science_outlined,
        'fantasy' => Icons.auto_awesome_outlined,
        _ => Icons.movie_outlined,
      },
    );
  }

  final String title;
  final String subtitle;
  final String url;
  final String category;
  final IconData icon;
}
