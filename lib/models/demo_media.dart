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
    this.backdropPath,
    this.cast = const [],
    this.seasons = const [],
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
    final seasonsValue = value['seasons'];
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
        (isTrailer != null && isTrailer is! bool) ||
        (seasonsValue != null && seasonsValue is! List)) {
      throw const FormatException('Katalog öğesinin alanları geçersiz.');
    }

    final uri = Uri.tryParse(url);
    if (url.isNotEmpty &&
        (uri == null || uri.scheme != 'https' || uri.host.isEmpty)) {
      throw const FormatException('Katalog video adresi HTTPS olmalı.');
    }
    final seasons = (seasonsValue as List? ?? const [])
        .map(DemoSeason.fromJson)
        .toList(growable: false);
    if (url.isEmpty && seasons.isEmpty) {
      throw const FormatException('Katalog video adresi veya sezon gerekli.');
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
      mediaType: type == 'series' || type == 'tv' ? 'tv' : 'movie',
      seasons: seasons,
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
  bool get isSeries => type == 'series' || type == 'tv' || mediaType == 'tv';
  final int? year;
  final bool isPrime;
  final bool isTrailer;
  final bool isTmdb;
  final int? tmdbId;
  final String mediaType;
  final double? voteAverage;
  final String? releaseDate;
  final String? posterPath;
  final String? backdropPath;
  final List<String> cast;
  final List<DemoSeason> seasons;

  String? get imageUrl {
    final path = posterPath;
    final source = path == null || path.isEmpty
        ? poster
        : path.startsWith('http') ? path : '$tmdbImageBaseUrl$path';
    return catalogImageUrl(source, videoUrl: url);
  }
}

class DemoSeason {
  const DemoSeason({required this.number, required this.episodes, this.title});

  factory DemoSeason.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['number'] is! int ||
        (value['number'] as int) < 0 ||
        (value['title'] != null && value['title'] is! String) ||
        value['episodes'] is! List) {
      throw const FormatException('Sezon alanları geçersiz.');
    }
    return DemoSeason(
      number: value['number'] as int,
      title: value['title'] as String?,
      episodes: (value['episodes'] as List)
          .map(DemoEpisode.fromJson)
          .toList(growable: false),
    );
  }

  final int number;
  final String? title;
  final List<DemoEpisode> episodes;
}

class DemoEpisode {
  const DemoEpisode({
    required this.number,
    required this.title,
    required this.streamUrl,
    this.thumbnail,
    this.durationMinutes,
  });

  factory DemoEpisode.fromJson(Object? value) {
    final duration = value is Map<String, dynamic>
        ? value['duration_minutes'] ?? value['duration']
        : null;
    if (value is! Map<String, dynamic> ||
        value['number'] is! int ||
        (value['number'] as int) < 1 ||
        value['title'] is! String ||
        (value['title'] as String).trim().isEmpty ||
        (value['stream_url'] != null && value['stream_url'] is! String) ||
        (value['thumbnail'] != null && value['thumbnail'] is! String) ||
        (duration != null && (duration is! int || duration < 0))) {
      throw const FormatException('Bölüm alanları geçersiz.');
    }
    final url = value['stream_url'] as String? ?? '';
    final uri = Uri.tryParse(url);
    if (url.isNotEmpty &&
        (uri == null || uri.scheme != 'https' || uri.host.isEmpty)) {
      throw const FormatException('Bölüm video adresi HTTPS olmalı.');
    }
    return DemoEpisode(
      number: value['number'] as int,
      title: (value['title'] as String).trim(),
      streamUrl: url,
      thumbnail: value['thumbnail'] as String?,
      durationMinutes: duration as int?,
    );
  }

  final int number;
  final String title;
  final String streamUrl;
  final String? thumbnail;
  final int? durationMinutes;
}
