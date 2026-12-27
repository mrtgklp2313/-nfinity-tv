import 'dart:convert';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/demo_media.dart';

class RemoteCatalogService {
  static final Uri _catalogUri = Uri.parse(
    'https://raw.githubusercontent.com/mrtgklp2313/-nfinity-tv/ana/assets/data/catalog.json',
  );
  static const _localCatalogAsset = 'assets/data/catalog.json';
  static const _requestTimeout = Duration(seconds: 10);

  static final _tmdbCache = CachedTmdbCatalog(
    loadLocal: () async =>
        _parseCatalog(await rootBundle.loadString(_localCatalogAsset)),
    loadRemote: () => loadCatalogData(),
  );

  static Future<Map<String, dynamic>> loadTmdbCatalogData({
    http.Client? client,
    Future<String> Function()? loadLocalCatalog,
    bool waitForTmdb = true,
  }) {
    if (client != null || loadLocalCatalog != null) {
      return loadCatalogData(client: client, loadLocalCatalog: loadLocalCatalog);
    }
    return _tmdbCache.load(waitForTmdb: waitForTmdb);
  }

  static Future<List<DemoMedia>> loadCatalog({
    http.Client? client,
    Future<String> Function()? loadLocalCatalog,
  }) async {
    final catalog = await loadTmdbCatalogData(
      client: client,
      loadLocalCatalog: loadLocalCatalog,
      waitForTmdb: false,
    );
    return (catalog['items'] as List)
        .map(DemoMedia.fromJson)
        .toList(growable: false);
  }

  static Future<Map<String, dynamic>> loadCatalogData({
    http.Client? client,
    Future<String> Function()? loadLocalCatalog,
  }) async {
    try {
      final request = client?.get(
            _catalogUri,
            headers: const {'Cache-Control': 'no-cache'},
          ) ??
          http.get(
            _catalogUri,
            headers: const {'Cache-Control': 'no-cache'},
          );
      final response = await request.timeout(_requestTimeout);
      if (response.statusCode != 200) {
        throw FormatException(
          'Katalog sunucusu HTTP ${response.statusCode} yanıtı verdi.',
        );
      }
      return _parseCatalog(response.body);
    } on Exception catch (remoteError) {
      try {
        final localJson = await (loadLocalCatalog ??
            () => rootBundle.loadString(_localCatalogAsset))();
        return _parseCatalog(localJson);
      } on Exception catch (localError) {
        throw CatalogLoadException(remoteError, localError);
      } on FlutterError catch (localError) {
        throw CatalogLoadException(remoteError, localError);
      }
    }
  }

  static Map<String, dynamic> _parseCatalog(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> || decoded['items'] is! List) {
      throw const FormatException('Katalog dosyasının biçimi geçersiz.');
    }
    if (decoded['categories'] != null && decoded['categories'] is! List) {
      throw const FormatException('Katalog kategorileri geçersiz.');
    }
    final tmdb = decoded['tmdb'];
    if (tmdb != null &&
        (tmdb is! Map<String, dynamic> ||
            tmdb['categories'] is! Map<String, dynamic> ||
            tmdb['details'] is! Map<String, dynamic> ||
            tmdb['search'] is! Map<String, dynamic>)) {
      throw const FormatException('TMDB önbelleği geçersiz.');
    }

    final items = (decoded['items'] as List)
        .map(DemoMedia.fromJson)
        .toList(growable: false);
    if (items.isEmpty) {
      throw const FormatException('Katalogda hiç içerik bulunamadı.');
    }
    return decoded;
  }
}

class CachedTmdbCatalog {
  CachedTmdbCatalog({required this.loadLocal, required this.loadRemote});

  final Future<Map<String, dynamic>> Function() loadLocal;
  final Future<Map<String, dynamic>> Function() loadRemote;
  Map<String, dynamic>? _snapshot;
  Future<Map<String, dynamic>>? _initial;
  Future<void>? _refresh;
  DateTime? _lastRefresh;

  Future<Map<String, dynamic>> load({bool waitForTmdb = false}) async {
    final catalog = _snapshot ?? await (_initial ??= _loadInitial());
    final hasTmdb = _hasTmdbCategories(catalog);
    final lastRefresh = _lastRefresh;
    if (_refresh == null &&
        (!hasTmdb ||
            lastRefresh == null ||
            DateTime.now().difference(lastRefresh) >=
                const Duration(minutes: 5))) {
      _lastRefresh = DateTime.now();
      _refresh = _refreshRemote();
    }
    final refresh = _refresh;
    if (waitForTmdb && !hasTmdb && refresh != null) {
      await refresh;
      return _snapshot ?? catalog;
    }
    return catalog;
  }

  Future<Map<String, dynamic>> _loadInitial() async {
    try {
      _snapshot = await loadLocal();
    } on Object {
      try {
        _snapshot = await loadRemote();
      } on Object {
        _initial = null;
        rethrow;
      }
    }
    return _snapshot!;
  }

  Future<void> _refreshRemote() async {
    try {
      final remote = await loadRemote();
      if (_hasTmdbCategories(remote) || !_hasTmdbCategories(_snapshot)) {
        _snapshot = remote;
      }
    } on Object {
      // Keep the last usable local or remote snapshot.
    } finally {
      _refresh = null;
    }
  }

  bool _hasTmdbCategories(Map<String, dynamic>? catalog) {
    final tmdb = catalog?['tmdb'];
    if (tmdb is! Map<String, dynamic>) return false;
    final categories = tmdb['categories'];
    if (categories is! Map || categories.isEmpty) return false;
    for (final pages in categories.values) {
      if (pages is! List || pages.isEmpty) return false;
      for (var index = 0; index < pages.length; index++) {
        final page = pages[index];
        if (page is! Map || page['page'] != index + 1) return false;
        final results = page['results'];
        if (results is! List || results.isEmpty) return false;
        for (final item in results) {
          if (item is! Map ||
              item['id'] is! num ||
              (item['title'] is! String && item['name'] is! String)) {
            return false;
          }
        }
      }
    }
    return true;
  }
}

class CatalogLoadException implements Exception {
  const CatalogLoadException(this.remoteError, this.localError);

  final Object remoteError;
  final Object localError;

  @override
  String toString() =>
      'Uzak ve yerel kataloglar yüklenemedi: $remoteError; $localError';
}
