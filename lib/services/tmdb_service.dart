import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/demo_media.dart';
import 'remote_catalog_service.dart';

export 'tmdb_config.dart';

class TmdbCategory {
  const TmdbCategory({
    required this.id,
    required this.title,
    required this.path,
    this.parameters = const {},
    this.mediaType = 'movie',
  });

  final String id;
  final String title;
  final String path;
  final Map<String, String> parameters;
  final String mediaType;

  static const homeCategories = [
    TmdbCategory(
      id: 'now_playing',
      title: 'Vizyondakiler',
      path: '/movie/now_playing',
      parameters: {'region': 'TR'},
    ),
    TmdbCategory(
      id: 'upcoming',
      title: 'Yakında Çıkacaklar',
      path: '/movie/upcoming',
      parameters: {'region': 'TR'},
    ),
    TmdbCategory(
      id: 'popular_tv',
      title: 'Popüler Diziler',
      path: '/tv/popular',
      mediaType: 'tv',
    ),
    TmdbCategory(
      id: 'turkish_tv',
      title: "Türkiye'de Popüler Yapımlar",
      path: '/discover/tv',
      parameters: {'with_origin_country': 'TR', 'sort_by': 'popularity.desc'},
      mediaType: 'tv',
    ),
    TmdbCategory(
      id: 'trending_movies',
      title: 'Trend Filmler',
      path: '/trending/movie/week',
    ),
    TmdbCategory(
      id: 'turkish_movies',
      title: 'Türkiye Filmleri',
      path: '/discover/movie',
      parameters: {'with_origin_country': 'TR', 'sort_by': 'popularity.desc'},
    ),
    TmdbCategory(
      id: 'international_movies',
      title: 'Dünyada Popüler Filmler',
      path: '/movie/popular',
    ),
    TmdbCategory(
      id: 'international_tv',
      title: 'Dünyada En Beğenilen Diziler',
      path: '/tv/top_rated',
      mediaType: 'tv',
    ),
  ];
}

class TmdbPage {
  const TmdbPage({
    required this.items,
    required this.page,
    required this.totalPages,
  });

  final List<DemoMedia> items;
  final int page;
  final int totalPages;
  bool get hasMore => page < totalPages;
}

class TmdbService {
  TmdbService({http.Client? client, String? apiKey, this.loadLocalCatalog})
      : _client = client;

  final http.Client? _client;
  final Future<String> Function()? loadLocalCatalog;
  Future<Map<String, dynamic>> _load() {
    return RemoteCatalogService.loadTmdbCatalogData(
      client: _client,
      loadLocalCatalog: loadLocalCatalog,
    );
  }

  Future<Map<String, dynamic>> _cache() async {
    final catalog = await _load();
    return catalog['tmdb'] as Map<String, dynamic>? ?? const {};
  }

  Future<TmdbPage> fetchCategory(
    TmdbCategory category, {
    int page = 1,
  }) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    final cache = await _cache();
    final categories = cache['categories'] as Map<String, dynamic>? ?? const {};
    final pages = categories[category.id];
    if (pages is! List || page > pages.length) {
      return TmdbPage(items: const [], page: page, totalPages: page);
    }
    final json = pages[page - 1];
    if (json is! Map<String, dynamic>) {
      throw const FormatException('TMDB kategori önbelleği geçersiz.');
    }
    final results = json['results'];
    if (results is! List) {
      throw const FormatException('TMDB kategori yanıtı geçersiz.');
    }

    final items = results
        .whereType<Map<String, dynamic>>()
        .map((item) => _mediaFromJson(item, category))
        .toList(growable: false);
    return TmdbPage(
      items: items,
      page: (json['page'] as num?)?.toInt() ?? page,
      totalPages: pages.length,
    );
  }

  Future<DemoMedia> fetchDetails(DemoMedia media) async {
    if (!media.isTmdb || media.tmdbId == null) {
      throw ArgumentError.value(media, 'media', 'TMDB item required');
    }
    final cache = await _cache();
    final details = cache['details'] as Map<String, dynamic>? ?? const {};
    final value = details['${media.mediaType}-${media.tmdbId}'];
    if (value is! Map<String, dynamic>) return media;
    final data = value;
    final overview = (data['overview'] as String?)?.trim() ?? '';
    return DemoMedia(
      title: _title(data, media.mediaType) ?? media.title,
      subtitle: media.subtitle,
      url: media.url,
      category: media.category,
      icon: media.icon,
      id: media.id,
      poster: media.poster,
      type: media.type,
      isTmdb: true,
      tmdbId: media.tmdbId,
      mediaType: media.mediaType,
      voteAverage: (data['vote_average'] as num?)?.toDouble() ??
          media.voteAverage,
      releaseDate: (data['release_date'] as String?) ??
          (data['first_air_date'] as String?) ??
          media.releaseDate,
      posterPath: (data['poster_path'] as String?) ?? media.posterPath,
      description: overview.isEmpty ? media.description : overview,
      year: _year(
        (data['release_date'] as String?) ??
            (data['first_air_date'] as String?),
      ) ?? media.year,
      isPrime: media.isPrime,
      isTrailer: media.isTrailer,
    );
  }

  Future<String?> fetchYoutubeTrailer(DemoMedia media) async {
    if (!media.isTmdb || media.tmdbId == null) return null;
    final cache = await _cache();
    final details = cache['details'] as Map<String, dynamic>? ?? const {};
    final data = details['${media.mediaType}-${media.tmdbId}'];
    if (data is! Map<String, dynamic>) return null;
    final key = data['youtube_trailer'];
    return key is String && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(key)
        ? key
        : null;
  }

  Future<DemoMedia?> searchMovie(String query) async {
    final cache = await _cache();
    final search = cache['search'] as Map<String, dynamic>? ?? const {};
    final candidate = search[query.trim().toLowerCase()];
    if (candidate is! Map<String, dynamic>) return null;
    return _mediaFromJson(candidate, const TmdbCategory(
      id: 'public_domain',
      title: 'Telifsiz Sinema Klasikleri',
      path: '/search/movie',
    ));
  }

  DemoMedia _mediaFromJson(
    Map<String, dynamic> item,
    TmdbCategory category,
  ) {
    final id = item['id'];
    final title = _title(item, category.mediaType);
    if (id is! num || title == null || title.trim().isEmpty) {
      throw const FormatException('TMDB içerik alanları geçersiz.');
    }
    final releaseDate = (item['release_date'] as String?) ??
        (item['first_air_date'] as String?);
    final overview = (item['overview'] as String?)?.trim() ?? '';
    final posterPath = item['poster_path'] as String?;
    return DemoMedia(
      title: title.trim(),
      subtitle: overview,
      url: '',
      category: category.title,
      icon: category.mediaType == 'tv'
          ? Icons.tv_outlined
          : Icons.movie_outlined,
      id: 'tmdb-${category.mediaType}-${id.toInt()}',
      description: overview,
      type: category.mediaType,
      year: _year(releaseDate),
      isTmdb: true,
      tmdbId: id.toInt(),
      mediaType: category.mediaType,
      voteAverage: (item['vote_average'] as num?)?.toDouble(),
      releaseDate: releaseDate,
      posterPath: posterPath,
    );
  }

  String? _title(Map<String, dynamic> item, String mediaType) {
    final title = mediaType == 'tv' ? item['name'] : item['title'];
    return title is String ? title : null;
  }

  int? _year(String? date) {
    if (date == null || date.length < 4) return null;
    return int.tryParse(date.substring(0, 4));
  }

  void close() {}
}

class TmdbApiException implements Exception {
  const TmdbApiException(this.statusCode, this.responseBody);

  final int statusCode;
  final String responseBody;

  @override
  String toString() => 'TMDB API request failed ($statusCode).';
}
