import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/demo_media.dart';
import 'tmdb_config.dart';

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
  TmdbService({http.Client? client, String? apiKey})
      : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _apiKey = apiKey ?? tmdbApiKey;

  final http.Client _client;
  final bool _ownsClient;
  final String _apiKey;

  Future<TmdbPage> fetchCategory(
    TmdbCategory category, {
    int page = 1,
  }) async {
    final json = await _get(
      category.path,
      parameters: {...category.parameters, 'page': '$page'},
    );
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
      totalPages: (json['total_pages'] as num?)?.toInt() ?? page,
    );
  }

  Future<DemoMedia> fetchDetails(DemoMedia media) async {
    if (!media.isTmdb || media.tmdbId == null) {
      throw ArgumentError.value(media, 'media', 'TMDB item required');
    }
    final data = await _get('/${media.mediaType}/${media.tmdbId}');
    var overview = (data['overview'] as String?)?.trim() ?? '';
    if (overview.isEmpty) {
      final english = await _get(
        '/${media.mediaType}/${media.tmdbId}',
        language: 'en-US',
      );
      overview = (english['overview'] as String?)?.trim() ?? '';
    }
    return DemoMedia(
      title: _title(data, media.mediaType) ?? media.title,
      subtitle: media.subtitle,
      url: media.url,
      category: media.category,
      icon: media.icon,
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
      ),
      isPrime: media.isPrime,
      isTrailer: media.isTrailer,
    );
  }

  Future<String?> fetchYoutubeTrailer(DemoMedia media) async {
    final path = '/${media.mediaType}/${media.tmdbId}/videos';
    var data = await _get(path);
    var key = _trailerKey(data['results']);
    if (key == null) {
      data = await _get(path, language: 'en-US');
      key = _trailerKey(data['results']);
    }
    return key;
  }

  String? _trailerKey(Object? value) {
    if (value is! List) return null;
    for (final entry in value.whereType<Map<String, dynamic>>()) {
      if (entry['site'] == 'YouTube' &&
          entry['type'] == 'Trailer' &&
          entry['key'] is String &&
          (entry['key'] as String).isNotEmpty) {
        return entry['key'] as String;
      }
    }
    return null;
  }

  Future<DemoMedia?> searchMovie(String query) async {
    final data = await _get(
      '/search/movie',
      parameters: {'query': query, 'include_adult': 'false'},
    );
    final results = data['results'];
    if (results is! List) return null;
    for (final candidate in results.whereType<Map<String, dynamic>>()) {
      final poster = candidate['poster_path'];
      final id = candidate['id'];
      if (poster is String && poster.isNotEmpty && id is num) {
        return _mediaFromJson(candidate, const TmdbCategory(
          id: 'public_domain',
          title: 'Telifsiz Sinema Klasikleri',
          path: '/search/movie',
        ));
      }
    }
    return null;
  }

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, String> parameters = const {},
    String language = 'tr-TR',
  }) async {
    if (_apiKey.isEmpty) {
      throw StateError('TMDB_API_KEY build define is not configured.');
    }
    final uri = Uri.parse('$tmdbBaseUrl$path').replace(
      queryParameters: {
        'api_key': _apiKey,
        'language': language,
        ...parameters,
      },
    );
    final response = await _client.get(uri).timeout(
          const Duration(seconds: 15),
        );
    if (response.statusCode != 200) {
      throw TmdbApiException(response.statusCode, response.body);
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('TMDB yanıtı bir JSON nesnesi değil.');
    }
    return decoded;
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

  void close() {
    if (_ownsClient) _client.close();
  }
}

class TmdbApiException implements Exception {
  const TmdbApiException(this.statusCode, this.responseBody);

  final int statusCode;
  final String responseBody;

  @override
  String toString() => 'TMDB API request failed ($statusCode).';
}
