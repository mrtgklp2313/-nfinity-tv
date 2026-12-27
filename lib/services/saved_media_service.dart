import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/demo_media.dart';

class SavedMediaService {
  static const _savedIdsKey = 'saved_tmdb_items';
  static const _savedMediaKey = 'saved_tmdb_media';

  static String keyFor(DemoMedia media) =>
      '${media.mediaType}_${media.tmdbId}';

  static Future<List<DemoMedia>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getStringList(_savedMediaKey) ?? const [];
    final media = <DemoMedia>[];
    for (final entry in stored) {
      try {
        final value = jsonDecode(entry);
        if (value is! Map<String, dynamic>) continue;
        final id = value['tmdbId'];
        final type = value['mediaType'];
        final title = value['title'];
        if (id is! int || type is! String || title is! String) continue;
        media.add(
          DemoMedia(
            id: '${type}_$id',
            title: title,
            subtitle: value['description'] as String? ?? '',
            url: value['url'] as String? ?? '',
            category: type == 'tv' ? 'Dizi' : 'Film',
            icon: type == 'tv' ? Icons.tv_outlined : Icons.movie_outlined,
            description: value['description'] as String?,
            year: value['year'] as int?,
            isTrailer: value['isTrailer'] == true,
            isTmdb: true,
            tmdbId: id,
            mediaType: type,
            voteAverage: (value['voteAverage'] as num?)?.toDouble(),
            releaseDate: value['releaseDate'] as String?,
            posterPath: value['posterPath'] as String?,
          ),
        );
      } on FormatException {
        continue;
      }
    }
    return media;
  }

  static Future<void> setSaved(DemoMedia media, bool saved) async {
    final preferences = await SharedPreferences.getInstance();
    final key = keyFor(media);
    final ids = preferences.getStringList(_savedIdsKey) ?? <String>[];
    final stored = preferences.getStringList(_savedMediaKey) ?? <String>[];
    ids.remove(key);
    stored.removeWhere((entry) {
      try {
        final value = jsonDecode(entry);
        return value is Map<String, dynamic> && value['key'] == key;
      } on FormatException {
        return false;
      }
    });

    if (saved) {
      ids.add(key);
      stored.add(
        jsonEncode({
          'key': key,
          'tmdbId': media.tmdbId,
          'mediaType': media.mediaType,
          'title': media.title,
          'url': media.url,
          'description': media.description,
          'year': media.year,
          'isTrailer': media.isTrailer,
          'voteAverage': media.voteAverage,
          'releaseDate': media.releaseDate,
          'posterPath': media.posterPath,
        }),
      );
    }
    await preferences.setStringList(_savedIdsKey, ids);
    await preferences.setStringList(_savedMediaKey, stored);
  }

  static Future<bool> contains(DemoMedia media) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences
            .getStringList(_savedIdsKey)
            ?.contains(keyFor(media)) ??
        false;
  }
}
