import 'package:flutter/material.dart';

import '../services/tmdb_config.dart';
import '../services/catalog_image_url.dart';

class DemoMedia {
  const DemoMedia({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.category,
    required this.icon,
    this.id,
    this.description,
    this.poster,
    this.type = 'movie',
    this.year,
    this.isPrime = false,
    this.isTrailer = false,
    this.isTmdb = false,
    this.tmdbId,
    this.mediaType = 'movie',
    this.voteAverage,
    this.releaseDate,
    this.posterPath,
  });

  factory DemoMedia.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Katalog öğesi bir JSON nesnesi olmalı.');
    }

    final title = value['title'];
    final subtitle = value['subtitle'] ?? value['description'];
    final url = value['url'] ?? value['stream_url'];
    final category = value['category'];
    final iconName = value['icon'] ?? value['type'];
    final poster = value['poster'];
    final id = value['id'];
    final description = value['description'];
    final type = value['type'];
    final year = value['year'];
    final isPrime = value['is_prime'];
    final isTrailer = value['is_trailer'];
    if (title is! String ||
        title.trim().isEmpty ||
        subtitle is! String ||
        url is! String ||
        category is! String ||
        iconName is! String ||
        (poster != null && poster is! String) ||
        (id != null && id is! String) ||
        (description != null && description is! String) ||
        (type != null && type is! String) ||
        (year != null && year is! int) ||
        (isPrime != null && isPrime is! bool) ||
        (isTrailer != null && isTrailer is! bool)) {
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
      id: id as String?,
      description: description as String?,
      poster: poster as String?,
      type: type as String? ?? 'movie',
      year: year as int?,
      isPrime: isPrime as bool? ?? false,
      isTrailer: isTrailer as bool? ?? false,
      icon: switch (iconName) {
        'science' => Icons.science_outlined,
        'fantasy' => Icons.auto_awesome_outlined,
        'series' => Icons.tv_outlined,
        _ => Icons.movie_outlined,
      },
    );
  }

  final String title;
  final String subtitle;
  final String url;
  String get streamUrl => url;
  final String category;
  final IconData icon;
  final String? id;
  final String? description;
  final String? poster;
  final String type;
  final int? year;
  final bool isPrime;
  final bool isTrailer;
  final bool isTmdb;
  final int? tmdbId;
  final String mediaType;
  final double? voteAverage;
  final String? releaseDate;
  final String? posterPath;

  String? get imageUrl {
    final path = posterPath;
    final source = path == null || path.isEmpty
        ? poster
        : path.startsWith('http') ? path : '$tmdbImageBaseUrl$path';
    return catalogImageUrl(source, videoUrl: url);
  }
}
