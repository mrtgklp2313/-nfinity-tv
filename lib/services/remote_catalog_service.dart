import 'dart:convert';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/demo_media.dart';

class RemoteCatalogService {
  static final Uri _catalogUri = Uri.parse(
    'https://raw.githubusercontent.com/mrtgklp2313/-nfinity-tv/ana/remote/catalog.json',
  );
  static const _localCatalogAsset = 'remote/catalog.json';
  static const _requestTimeout = Duration(seconds: 10);

  static Future<List<DemoMedia>> loadCatalog({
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

  static List<DemoMedia> _parseCatalog(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> || decoded['items'] is! List) {
      throw const FormatException('Katalog dosyasının biçimi geçersiz.');
    }
    if (decoded['categories'] != null && decoded['categories'] is! List) {
      throw const FormatException('Katalog kategorileri geçersiz.');
    }

    final items = (decoded['items'] as List)
        .map(DemoMedia.fromJson)
        .toList(growable: false);
    if (items.isEmpty) {
      throw const FormatException('Katalogda hiç içerik bulunamadı.');
    }
    return items;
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
