import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AdminEpisode {
  const AdminEpisode({
    required this.number,
    required this.title,
    required this.streamUrl,
    this.thumbnail = '',
    this.durationMinutes,
  });

  final int number;
  final String title;
  final String streamUrl;
  final String thumbnail;
  final int? durationMinutes;

  factory AdminEpisode.fromJson(Map<String, dynamic> json) => AdminEpisode(
        number: json['number'] as int,
        title: json['title'] as String,
        streamUrl: json['stream_url'] as String,
        thumbnail: json['thumbnail'] as String? ?? '',
        durationMinutes: json['duration_minutes'] as int?,
      );

  Map<String, Object> toJson() => {
        'number': number,
        'title': title,
        'stream_url': streamUrl,
        if (thumbnail.isNotEmpty) 'thumbnail': thumbnail,
        if (durationMinutes != null) 'duration_minutes': durationMinutes!,
      };
}

class AdminSeason {
  const AdminSeason({required this.number, this.title = '', required this.episodes});

  final int number;
  final String title;
  final List<AdminEpisode> episodes;

  factory AdminSeason.fromJson(Map<String, dynamic> json) => AdminSeason(
        number: json['number'] as int,
        title: json['title'] as String? ?? '',
        episodes: (json['episodes'] as List)
            .map((item) => AdminEpisode.fromJson(item as Map<String, dynamic>))
            .toList(),
      );

  Map<String, Object> toJson() => {
        'number': number,
        if (title.isNotEmpty) 'title': title,
        'episodes': episodes.map((item) => item.toJson()).toList(),
      };
}

class AdminMedia {
  const AdminMedia({
    required this.title,
    required this.category,
    required this.poster,
    required this.url,
    required this.description,
    required this.isSeries,
    required this.featured,
    this.id,
    this.seasons = const [],
  });

  final String? id;
  final String title;
  final String category;
  final String poster;
  final String url;
  final String description;
  final bool isSeries;
  final bool featured;
  final List<AdminSeason> seasons;

  AdminMedia copyWith({String? id, bool? featured}) => AdminMedia(
        id: id ?? this.id,
        title: title,
        category: category,
        poster: poster,
        url: url,
        description: description,
        isSeries: isSeries,
        featured: featured ?? this.featured,
        seasons: seasons,
      );

  AdminMedia withoutFeatured() => copyWith(featured: false);

  factory AdminMedia.fromJson(Map<String, dynamic> json) => AdminMedia(
        id: json['id'] as String?,
        title: json['title'] as String,
        category: json['category'] as String,
        poster: json['poster'] as String,
        url: json['url'] as String,
        description: json['description'] as String,
        isSeries: json['isSeries'] as bool,
        featured: json['featured'] as bool,
        seasons: (json['seasons'] as List? ?? [])
            .map((item) => AdminSeason.fromJson(item as Map<String, dynamic>))
            .toList(),
      );

  Map<String, Object> toJson() => {
        'title': title,
        'category': category,
        'poster': poster,
        'url': url,
        'description': description,
        'isSeries': isSeries,
        'featured': featured,
        if (id != null) 'id': id!,
        if (seasons.isNotEmpty)
          'seasons': seasons.map((item) => item.toJson()).toList(),
      };

  Map<String, Object> toCatalogJson() => {
        if (id != null) 'id': id!,
        'title': title,
        'description': description,
        'poster': poster,
        'stream_url': url,
        'type': isSeries ? 'series' : 'movie',
        'category': category,
        'featured': featured,
        if (isSeries && seasons.isNotEmpty)
          'seasons': seasons.map((item) => item.toJson()).toList(),
      };
}

class AdminService {
  static const _pinKey = 'admin_pin_v1';
  static const _mediaKey = 'admin_media_v1';
  static const _announcementKey = 'admin_announcement_v1';
  static final _catalogUri = Uri.parse(
    'https://raw.githubusercontent.com/mrtgklp2313/-nfinity-tv/ana/remote/catalog.json',
  );

  static String newMediaId() => 'admin_${DateTime.now().microsecondsSinceEpoch}_${_idSequence++}';
  static int _idSequence = 0;

  static Future<({String json, bool bundled})> loadCatalogSource() async {
    try {
      final response = await http.get(_catalogUri, headers: const {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) throw const FormatException('HTTP error');
      _catalogObject(response.body);
      return (json: response.body, bundled: false);
    } catch (_) {
      final source = await rootBundle.loadString('remote/catalog.json');
      _catalogObject(source);
      return (json: source, bundled: true);
    }
  }

  static Map<String, dynamic> _catalogObject(String source) {
    final catalog = jsonDecode(source);
    if (catalog is! Map<String, dynamic> ||
        catalog['items'] is! List ||
        (catalog['categories'] != null && catalog['categories'] is! List)) {
      throw const FormatException('Katalog biçimi geçersiz.');
    }
    return catalog;
  }

  static String exportCatalog(String source, List<AdminMedia> media) {
    final catalog = _catalogObject(source);
    final items = List<dynamic>.of(catalog['items'] as List);
    final categories = List<dynamic>.of(catalog['categories'] as List? ?? []);
    for (final item in media) {
      if (item.id == null || item.id!.isEmpty) {
        throw const FormatException('İçerik kimliği eksik.');
      }
      final matches = <int>[
        for (var i = 0; i < items.length; i++)
          if (items[i] is Map && items[i]['id'] == item.id) i,
      ];
      if (matches.length > 1) throw const FormatException('Tekrarlanan içerik kimliği.');
      final exported = item.toCatalogJson();
      if (matches.isEmpty) {
        items.add(exported);
      } else {
        final existing = Map<String, dynamic>.from(items[matches.single] as Map);
        existing.remove('url');
        if (!item.isSeries || item.seasons.isEmpty) existing.remove('seasons');
        if (item.isSeries && item.seasons.isNotEmpty && existing['seasons'] is List) {
          final oldSeasons = existing['seasons'] as List;
          exported['seasons'] = item.seasons.map((season) {
            final old = oldSeasons.whereType<Map>().where((s) => s['number'] == season.number);
            final merged = old.isEmpty ? <String, dynamic>{} : Map<String, dynamic>.from(old.first);
            final oldEpisodes = merged['episodes'] is List ? merged['episodes'] as List : const [];
            merged.remove('title');
            merged.addAll(season.toJson());
            merged['episodes'] = season.episodes.map((episode) {
              final matches = oldEpisodes.whereType<Map>().where((e) => e['number'] == episode.number);
              final result = matches.isEmpty ? <String, dynamic>{} : Map<String, dynamic>.from(matches.first);
              result.remove('thumbnail');
              result.remove('duration_minutes');
              result.remove('duration');
              result.addAll(episode.toJson());
              return result;
            }).toList();
            return merged;
          }).toList();
        }
        existing.addAll(exported);
        items[matches.single] = existing;
      }
      if (!categories.contains(item.category)) categories.add(item.category);
    }
    catalog['items'] = items;
    catalog['categories'] = categories;
    return const JsonEncoder.withIndent('  ').convert(catalog);
  }

  static Future<bool> checkPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    return pin == (prefs.getString(_pinKey) ?? '1453');
  }

  static Future<void> setPin(String pin) async {
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      throw const FormatException('PIN 4 rakam olmalı.');
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_pinKey, pin)) throw StateError('PIN kaydedilemedi.');
  }

  static Future<List<AdminMedia>> loadMedia() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_mediaKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List<dynamic>)
        .map((item) => AdminMedia.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveMedia(List<AdminMedia> media) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      _mediaKey,
      jsonEncode(media.map((item) => item.toJson()).toList()),
    )) {
      throw StateError('İçerik kaydedilemedi.');
    }
  }

  static Future<String> loadAnnouncement() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_announcementKey) ?? '';
  }

  static Future<void> saveAnnouncement(String text) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_announcementKey, text)) {
      throw StateError('Duyuru kaydedilemedi.');
    }
  }
}
