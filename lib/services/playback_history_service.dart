import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/demo_media.dart';

class PlaybackHistoryEntry {
  const PlaybackHistoryEntry({
    required this.media,
    required this.streamUrl,
    required this.position,
    required this.duration,
    this.seasonNumber,
    this.episodeNumber,
  });

  final DemoMedia media;
  final String streamUrl;
  final Duration position;
  final Duration duration;
  final int? seasonNumber;
  final int? episodeNumber;

  String get mediaKey {
    if (media.isTmdb && media.tmdbId != null) {
      return 'tmdb:${media.mediaType}:${media.tmdbId}';
    }
    final id = media.id;
    final legacyTmdbId =
        id == null ? null : RegExp(r'^tmdb-(movie|tv)-(\d+)$').firstMatch(id);
    if (legacyTmdbId != null) {
      return 'tmdb:${legacyTmdbId[1]}:${legacyTmdbId[2]}';
    }
    return id?.isNotEmpty == true
        ? 'id:$id'
        : media.isSeries
            ? 'series:${media.title.toLowerCase()}'
            : 'url:${media.url.isNotEmpty ? media.url : streamUrl}';
  }

  String get key => jsonEncode([mediaKey, seasonNumber, episodeNumber]);

  Map<String, Object?> toJson() => {
        'media': {
          'id': media.id,
          'title': media.title,
          'subtitle': media.subtitle,
          'url': media.url,
          'category': media.category,
          'icon': media.isSeries ? 'series' : 'movie',
          'type': media.isSeries ? 'series' : media.type,
          'description': media.description,
          'poster': media.imageUrl,
          'year': media.year,
          'is_prime': media.isPrime,
          'is_trailer': media.isTrailer,
          'is_tmdb': media.isTmdb,
          'tmdb_id': media.tmdbId,
          'media_type': media.mediaType,
          'vote_average': media.voteAverage,
          'release_date': media.releaseDate,
          'poster_path': media.posterPath,
          'seasons': [
            for (final season in media.seasons)
              {
                'number': season.number,
                'title': season.title,
                'episodes': [
                  for (final episode in season.episodes)
                    {
                      'number': episode.number,
                      'title': episode.title,
                      'stream_url': episode.streamUrl,
                      'thumbnail': episode.thumbnail,
                      'duration_minutes': episode.durationMinutes,
                    },
                ],
              },
          ],
        },
        'streamUrl': streamUrl,
        'position': position.inMilliseconds,
        'duration': duration.inMilliseconds,
        'season': seasonNumber,
        'episode': episodeNumber,
      };

  static PlaybackHistoryEntry fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['streamUrl'] is! String ||
        (value['streamUrl'] as String).isEmpty ||
        value['position'] is! int ||
        (value['position'] as int) <= 0 ||
        value['duration'] is! int ||
        (value['duration'] as int) < 0 ||
        (value['season'] != null && value['season'] is! int) ||
        (value['episode'] != null && value['episode'] is! int) ||
        ((value['season'] == null) != (value['episode'] == null)) ||
        value['media'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid playback history');
    }
    final mediaJson = Map<String, dynamic>.from(value['media'] as Map);
    final originalUrl = mediaJson['url'];
    final seasons = mediaJson['seasons'];
    if (originalUrl == '' &&
        (seasons == null || seasons is List && seasons.isEmpty)) {
      mediaJson['url'] = value['streamUrl'];
    }
    final parsed = DemoMedia.fromJson(mediaJson);
    final isTmdb = mediaJson['is_tmdb'];
    final tmdbId = mediaJson['tmdb_id'];
    final mediaType = mediaJson['media_type'];
    final voteAverage = mediaJson['vote_average'];
    final releaseDate = mediaJson['release_date'];
    final posterPath = mediaJson['poster_path'];
    if ((isTmdb != null && isTmdb is! bool) ||
        (tmdbId != null && tmdbId is! int) ||
        (mediaType != null && mediaType is! String) ||
        (voteAverage != null && voteAverage is! num) ||
        (releaseDate != null && releaseDate is! String) ||
        (posterPath != null && posterPath is! String)) {
      throw const FormatException('Invalid playback media metadata');
    }
    final media = DemoMedia(
      title: parsed.title,
      subtitle: parsed.subtitle,
      url: originalUrl as String,
      category: parsed.category,
      icon: parsed.icon,
      id: parsed.id,
      description: parsed.description,
      poster: parsed.poster,
      type: parsed.type,
      year: parsed.year,
      isPrime: parsed.isPrime,
      isTrailer: parsed.isTrailer,
      isTmdb: isTmdb as bool? ?? false,
      tmdbId: tmdbId as int?,
      mediaType: mediaType as String? ?? parsed.mediaType,
      voteAverage: (voteAverage as num?)?.toDouble(),
      releaseDate: releaseDate as String?,
      posterPath: posterPath as String?,
      seasons: parsed.seasons,
    );
    return PlaybackHistoryEntry(
      media: media,
      streamUrl: value['streamUrl'] as String,
      position: Duration(milliseconds: value['position'] as int),
      duration: Duration(milliseconds: value['duration'] as int),
      seasonNumber: value['season'] as int?,
      episodeNumber: value['episode'] as int?,
    );
  }
}

class PlaybackHistoryService {
  static const _key = 'playback_history_v1';
  static final ValueNotifier<int> revision = ValueNotifier(0);
  static Future<void> _queue = Future.value();

  static Future<List<PlaybackHistoryEntry>> load() async {
    await _queue;
    return _read();
  }

  static Future<List<PlaybackHistoryEntry>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = <PlaybackHistoryEntry>[];
    for (final item in prefs.getStringList(_key) ?? const <String>[]) {
      try {
        entries.add(PlaybackHistoryEntry.fromJson(jsonDecode(item)));
      } on Object {
        // Ignore invalid or obsolete local entries.
      }
    }
    return entries;
  }

  static Future<Duration> positionFor(PlaybackHistoryEntry entry) async {
    try {
      final entries = await load();
      for (final saved in entries) {
        if (saved.key == entry.key) return saved.position;
      }
    } on Object catch (error) {
      debugPrint('Could not restore playback position: $error');
    }
    return Duration.zero;
  }

  static Future<void> save(PlaybackHistoryEntry entry, {bool completed = false}) {
    return capture(() async => entry, completed: completed);
  }

  static Future<void> capture(
    Future<PlaybackHistoryEntry?> Function() getEntry, {
    bool completed = false,
  }) {
    final operation = _queue.then((_) async {
      final entry = await getEntry();
      if (entry == null) return;
      final entries = await _read();
      final existing = entries.any((item) => item.key == entry.key);
      if (!completed && entry.position < const Duration(seconds: 1)) return;
      if (completed && !existing) return;
      entries.removeWhere((item) => item.key == entry.key);
      if (!completed) entries.insert(0, entry);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _key,
        entries.take(100).map((item) => jsonEncode(item.toJson())).toList(),
      );
      revision.value++;
    });
    _queue = operation.catchError((Object error) {
      debugPrint('Could not save playback history: $error');
    });
    return _queue;
  }
}
