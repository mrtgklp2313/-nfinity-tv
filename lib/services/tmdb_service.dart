import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/demo_media.dart';
import '../video/youtube_video_id.dart';
import 'tmdb_config.dart';

export 'tmdb_config.dart';

const String tmdbCatalogUrl =
    'https://raw.githubusercontent.com/mrtgklp2313/-nfinity-tv/ana/assets/data/catalog.json';
const String _bundledCatalogAsset = 'assets/data/catalog.json';

final http.Client _sharedHttpClient = http.Client();

class TmdbCategory {
  const TmdbCategory({
    required this.id,
    required this.title,
    required this.path,
    this.parameters = const {},
    this.mediaType = 'movie',
    this.sourceIds = const [],
  });

  final String id;
  final String title;
  final String path;
  final Map<String, String> parameters;
  final String mediaType;
  final List<String> sourceIds;

  static const turkishShowcase = [
    TmdbCategory(
      id: 'showcase_turkish_tv',
      title: 'Popüler Türk Dizileri',
      path: '/discover/tv',
      mediaType: 'tv',
      sourceIds: ['turkish_tv'],
    ),
    TmdbCategory(
      id: 'turkish_cinema',
      title: 'Türk Sineması Seçkisi',
      path: '/discover/movie',
      sourceIds: ['local_movies', 'top_rated_turkish_movies'],
    ),
    TmdbCategory(
      id: 'turkey_releases',
      title: "Türkiye'de Vizyondakiler & Yakında",
      path: '/movie/now_playing',
      sourceIds: ['now_playing', 'upcoming'],
    ),
  ];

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
      id: 'local_movies',
      title: "Türkiye'de Popüler Filmler",
      path: '/discover/movie',
      parameters: {'with_origin_country': 'TR', 'sort_by': 'popularity.desc'},
    ),
    TmdbCategory(
      id: 'foreign_movies',
      title: 'Uluslararası Popüler Filmler',
      path: '/discover/movie',
      parameters: {
        'with_original_language': 'en',
        'sort_by': 'popularity.desc',
      },
    ),
    TmdbCategory(
      id: 'trending_movies',
      title: 'Trend Filmler',
      path: '/trending/movie/week',
    ),
    TmdbCategory(
      id: 'popular_movies',
      title: 'Uluslararası Popüler Filmler',
      path: '/movie/popular',
    ),
    TmdbCategory(
      id: 'top_rated_turkish_movies',
      title: 'En Beğenilen Türk Filmleri',
      path: '/discover/movie',
      parameters: {
        'with_origin_country': 'TR',
        'vote_count.gte': '50',
        'sort_by': 'vote_average.desc',
      },
    ),
  ];
}

class TmdbPage {
  const TmdbPage({
    required this.items,
    required this.page,
    required this.totalPages,
    this.title,
  });

  final List<DemoMedia> items;
  final int page;
  final int totalPages;
  final String? title;
  bool get hasMore => page < totalPages;
}

class TmdbService {
  TmdbService({
    http.Client? client,
    String? apiKey,
    Uri? cacheUri,
    Future<String> Function()? loadBundledCatalog,
  })  : _client = client ?? _sharedHttpClient,
        _usesSharedClient = client == null,
        _cacheUri = cacheUri ?? Uri.parse(tmdbCatalogUrl),
        _loadBundledCatalog =
            loadBundledCatalog ?? (() => rootBundle.loadString(_bundledCatalogAsset));

  final http.Client _client;
  final bool _usesSharedClient;
  final Uri _cacheUri;
  final Future<String> Function() _loadBundledCatalog;
  static Future<Map<String, dynamic>>? _sharedCatalogFuture;
  Future<Map<String, dynamic>>? _catalogFuture;

  static void invalidateCache() {
    _sharedCatalogFuture = null;
  }

  Future<TmdbPage> fetchCategory(
    TmdbCategory category, {
    int page = 1,
  }) async {
    if (category.sourceIds.isNotEmpty) {
      if (page != 1) {
        return TmdbPage(items: const [], page: page, totalPages: 1);
      }
      final seen = <int?>{};
      final items = <DemoMedia>[];
      for (final id in category.sourceIds) {
        final source = TmdbCategory.homeCategories.firstWhere(
          (entry) => entry.id == id,
        );
        final result = await fetchCategory(source);
        items.addAll(result.items.where((item) => seen.add(item.tmdbId)));
      }
      return TmdbPage(items: items, page: 1, totalPages: 1);
    }
    final catalog = await _catalog();
    final categories = catalog['categories'];
    final categoryData = categories is Map<String, dynamic>
        ? categories[category.id]
        : null;
    final genre = int.tryParse(category.parameters['with_genres'] ?? '');
    if (categoryData == null && genre != null && page == 1 &&
        categories is Map<String, dynamic>) {
      final seen = <int>{};
      final items = <DemoMedia>[];
      for (final source in TmdbCategory.homeCategories.where(
        (source) => source.mediaType == category.mediaType,
      )) {
        final data = categories[source.id];
        final pages = data is Map<String, dynamic> ? data['pages'] : null;
        if (pages is! List) continue;
        for (final cachedPage in pages.whereType<Map<String, dynamic>>()) {
          final results = cachedPage['results'];
          if (results is! List) continue;
          for (final item in results.whereType<Map<String, dynamic>>()) {
            final id = item['id'];
            final genres = item['genre_ids'];
            if (id is num && genres is List && genres.contains(genre) &&
                seen.add(id.toInt())) {
              items.add(_mediaFromJson(item, category));
            }
          }
        }
      }
      return TmdbPage(items: items, page: 1, totalPages: 1);
    }
    final pages = categoryData is Map<String, dynamic>
        ? categoryData['pages']
        : null;
    final cachedPages = pages is List
        ? pages.whereType<Map<String, dynamic>>().toList(growable: false)
        : const <Map<String, dynamic>>[];
    final pageData = cachedPages.cast<Map<String, dynamic>?>().firstWhere(
          (entry) => (entry?['page'] as num?)?.toInt() == page,
          orElse: () => null,
        );
    if (pageData == null) {
      return TmdbPage(items: const [], page: page, totalPages: cachedPages.length);
    }

    final results = pageData['results'];
    if (results is! List) {
      throw const FormatException('TMDB kategori yanıtı geçersiz.');
    }
    final items = results
        .whereType<Map<String, dynamic>>()
        .map((item) => _mediaFromJson(item, category))
        .toList(growable: false);
    return TmdbPage(
      items: items,
      page: (pageData['page'] as num?)?.toInt() ?? page,
      totalPages: (pageData['total_pages'] as num?)?.toInt() ??
          cachedPages.length,
      title: categoryData is Map<String, dynamic>
          ? categoryData['title'] as String?
          : null,
    );
  }

  Future<DemoMedia> fetchDetails(DemoMedia media) async {
    if (!media.isTmdb || media.tmdbId == null) {
      throw ArgumentError.value(media, 'media', 'TMDB item required');
    }
    final catalog = await _catalog();
    final details = catalog['details'];
    final data = details is Map<String, dynamic>
        ? details[_itemKey(media.mediaType, media.tmdbId!)]
        : null;
    if (data is! Map<String, dynamic>) return media;

    final overview = (data['overview'] as String?)?.trim() ?? '';
    final credits = data['credits'];
    final cast = credits is Map<String, dynamic> ? credits['cast'] : null;
    return DemoMedia(
      title: _title(data, media.mediaType) ?? media.title,
      subtitle: media.subtitle,
      url: media.url,
      category: media.category,
      icon: media.icon,
      poster: media.poster,
      isTmdb: true,
      tmdbId: media.tmdbId,
      mediaType: media.mediaType,
      voteAverage:
          (data['vote_average'] as num?)?.toDouble() ?? media.voteAverage,
      releaseDate: (data['release_date'] as String?) ??
          (data['first_air_date'] as String?) ??
          media.releaseDate,
      posterPath: (data['poster_path'] as String?) ?? media.posterPath,
      backdropPath: (data['backdrop_path'] as String?) ?? media.backdropPath,
      cast: cast is List
          ? cast.whereType<Map<String, dynamic>>()
              .map((person) => person['name'])
              .whereType<String>()
              .where((name) => name.isNotEmpty)
              .take(8)
              .toList()
          : media.cast,
      description: overview.isEmpty ? media.description : overview,
      year: _year(
        (data['release_date'] as String?) ??
            (data['first_air_date'] as String?),
      ) ??
          media.year,
      isPrime: media.isPrime,
      isTrailer: media.isTrailer,
    );
  }

  Future<String?> fetchYoutubeTrailer(DemoMedia media) async {
    final videoId = youtubeVideoId(media.url);
    if (videoId != null) return videoId;
    if (media.tmdbId == null) return null;
    final catalog = await _catalog();
    final trailers = catalog['trailers'];
    if (trailers is! Map<String, dynamic>) return null;
    final key = trailers[_itemKey(media.mediaType, media.tmdbId!)];
    return key is String && key.isNotEmpty ? key : null;
  }

  Future<DemoMedia?> searchMovie(String query) async {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return null;
    final catalog = await _catalog();
    final categories = catalog['categories'];
    if (categories is! Map<String, dynamic>) return null;

    final candidates = <Map<String, dynamic>>[];
    for (final entry in categories.values.whereType<Map<String, dynamic>>()) {
      final pages = entry['pages'];
      if (pages is! List) continue;
      for (final page in pages.whereType<Map<String, dynamic>>()) {
        final results = page['results'];
        if (results is List) {
          candidates.addAll(results.whereType<Map<String, dynamic>>());
        }
      }
    }
    final matches = candidates.where((item) {
      final title = _title(item, 'movie')?.toLowerCase();
      return title != null &&
          (title == normalizedQuery ||
              title.contains(normalizedQuery) ||
              normalizedQuery.contains(title)) &&
          item['poster_path'] is String &&
          item['id'] is num;
    });
    if (matches.isEmpty) return null;
    final candidate = matches.first;
    return _mediaFromJson(
      candidate,
      const TmdbCategory(
        id: 'public_domain',
        title: 'Telifsiz Sinema Klasikleri',
        path: '/search/movie',
      ),
    );
  }

  Future<List<DemoMedia>> searchCatalog(String query) async {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return const [];
    final catalog = await _catalog();
    final categories = catalog['categories'];
    if (categories is! Map<String, dynamic>) return const [];

    final matches = <DemoMedia>[];
    final seen = <String>{};
    for (final category in TmdbCategory.homeCategories) {
      final data = categories[category.id];
      final pages = data is Map<String, dynamic> ? data['pages'] : null;
      if (pages is! List) continue;
      for (final page in pages.whereType<Map<String, dynamic>>()) {
        final results = page['results'];
        if (results is! List) continue;
        for (final item in results.whereType<Map<String, dynamic>>()) {
          final title = _title(item, category.mediaType);
          final id = item['id'];
          if (title == null ||
              !title.toLowerCase().contains(normalizedQuery) ||
              id is! num ||
              !seen.add('${category.mediaType}-${id.toInt()}')) {
            continue;
          }
          matches.add(_mediaFromJson(item, category));
        }
      }
    }
    return matches;
  }

  Future<Map<String, dynamic>> _catalog() {
    if (_usesSharedClient) {
      return _sharedCatalogFuture ??= _loadCatalog();
    }
    return _catalogFuture ??= _loadCatalog();
  }

  Future<Map<String, dynamic>> _loadCatalog() async {
    try {
      final response = await _client
          .get(_cacheUri, headers: const {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 3));
      if (response.statusCode != 200) {
        throw FormatException('Catalog HTTP ${response.statusCode}.');
      }
      return _parseCatalog(response.body, requireItems: true);
    } on Exception {
      try {
        return _parseCatalog(await _loadBundledCatalog());
      } on Exception catch (error) {
        throw TmdbCatalogLoadException(error);
      } on FlutterError catch (error) {
        throw TmdbCatalogLoadException(error);
      }
    }
  }

  Map<String, dynamic> _parseCatalog(
    String source, {
    bool requireItems = false,
  }) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> ||
        decoded['categories'] is! Map<String, dynamic> ||
        (decoded['categories'] as Map<String, dynamic>).isEmpty) {
      throw const FormatException('TMDB catalog format is invalid.');
    }
    final categories = decoded['categories'] as Map<String, dynamic>;
    var hasValidPage = false;
    var hasResults = false;
    for (final category in categories.values) {
      if (category is! Map<String, dynamic> || category['pages'] is! List) {
        throw const FormatException('TMDB catalog category is invalid.');
      }
      for (final page in category['pages'] as List) {
        if (page is! Map<String, dynamic> || page['results'] is! List) {
          throw const FormatException('TMDB catalog page is invalid.');
        }
        hasValidPage = true;
        if ((page['results'] as List)
            .any((item) => item is Map<String, dynamic>)) {
          hasResults = true;
        }
      }
    }
    if (!hasValidPage || (requireItems && !hasResults)) {
      throw const FormatException('TMDB catalog contains no media items.');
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
    return DemoMedia(
      title: title.trim(),
      subtitle: overview,
      url: (item['video_url'] as String?) ?? '',
      category: category.title,
      icon: category.mediaType == 'tv'
          ? Icons.tv_outlined
          : Icons.movie_outlined,
      id: 'tmdb-${category.mediaType}-${id.toInt()}',
      description: overview,
      type: category.mediaType,
      year: _year(releaseDate),
      isTrailer: item['is_trailer'] == true,
      isTmdb: true,
      tmdbId: id.toInt(),
      mediaType: category.mediaType,
      voteAverage: (item['vote_average'] as num?)?.toDouble(),
      releaseDate: releaseDate,
      posterPath: item['poster_path'] as String?,
    );
  }

  String? _title(Map<String, dynamic> item, String mediaType) {
    final title = mediaType == 'tv' ? item['name'] : item['title'];
    return title is String ? title : null;
  }

  String _itemKey(String mediaType, int id) => '$mediaType-$id';

  int? _year(String? date) {
    if (date == null || date.length < 4) return null;
    return int.tryParse(date.substring(0, 4));
  }

  void close() {}
}

class TmdbCatalogLoadException implements Exception {
  const TmdbCatalogLoadException(this.localError);

  final Object localError;

  @override
  String toString() => 'TMDB catalog could not be loaded: $localError';
}

class TmdbApiException implements Exception {
  const TmdbApiException(this.statusCode, this.responseBody);

  final int statusCode;
  final String responseBody;

  @override
  String toString() => 'TMDB API request failed ($statusCode).';
}
