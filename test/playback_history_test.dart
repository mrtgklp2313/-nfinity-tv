import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/models/demo_media.dart';
import 'package:infinity_tv/services/playback_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const media = DemoMedia(
    id: 'series-1',
    title: 'Dizi',
    subtitle: '',
    url: '',
    category: 'Dizi',
    icon: Icons.tv,
    type: 'series',
    seasons: [
      DemoSeason(number: 2, episodes: [
        DemoEpisode(number: 1, title: 'Bir', streamUrl: 'https://example.com/a'),
        DemoEpisode(number: 2, title: 'İki', streamUrl: 'https://example.com/a'),
      ]),
    ],
  );

  PlaybackHistoryEntry entry(int episode, int seconds) => PlaybackHistoryEntry(
        media: media,
        streamUrl: 'https://example.com/a',
        seasonNumber: 2,
        episodeNumber: episode,
        position: Duration(seconds: seconds),
        duration: const Duration(minutes: 10),
      );

  test('persists independent episodes even when their URLs match', () async {
    await PlaybackHistoryService.save(entry(1, 25));
    await PlaybackHistoryService.save(entry(2, 45));
    final loaded = await PlaybackHistoryService.load();
    expect(loaded.map((item) => item.episodeNumber), [2, 1]);
    expect(loaded.first.media.seasons.single.episodes.length, 2);
    expect(await PlaybackHistoryService.positionFor(entry(1, 0)),
        const Duration(seconds: 25));
    expect(await PlaybackHistoryService.positionFor(entry(2, 0)),
        const Duration(seconds: 45));
  });

  test('orders queued writes and removes only a completed episode', () async {
    final writes = [
      PlaybackHistoryService.save(entry(1, 10)),
      PlaybackHistoryService.save(entry(2, 20)),
      PlaybackHistoryService.save(entry(1, 30)),
    ];
    await Future.wait(writes);
    expect((await PlaybackHistoryService.load()).first.position,
        const Duration(seconds: 30));
    await PlaybackHistoryService.save(entry(1, 0), completed: true);
    expect(await PlaybackHistoryService.positionFor(entry(1, 0)), Duration.zero);
    expect(await PlaybackHistoryService.positionFor(entry(2, 0)),
        const Duration(seconds: 20));
  });

  test('ignores malformed entries and zero-position starts', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('playback_history_v1', ['not json', '{}']);
    await PlaybackHistoryService.save(entry(1, 0));
    expect(await PlaybackHistoryService.load(), isEmpty);
  });

  test('restores a TMDB trailer with an empty media URL and stable identity',
      () async {
    const movie = DemoMedia(
      title: 'Movie',
      subtitle: '',
      url: '',
      category: 'Film',
      icon: Icons.movie,
      isTmdb: true,
      tmdbId: 123,
      mediaType: 'movie',
      posterPath: '/poster.jpg',
    );
    const first = PlaybackHistoryEntry(
      media: movie,
      streamUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      position: Duration(seconds: 42),
      duration: Duration(minutes: 2),
    );
    await PlaybackHistoryService.save(first);
    final restored = (await PlaybackHistoryService.load()).single;
    expect(restored.media.url, isEmpty);
    expect(restored.streamUrl, first.streamUrl);
    expect(restored.media.isTmdb, isTrue);
    expect(restored.media.tmdbId, 123);
    expect(restored.media.mediaType, 'movie');
    expect(restored.media.posterPath, '/poster.jpg');
    expect(restored.key, first.key);

    const refreshed = PlaybackHistoryEntry(
      media: DemoMedia(
        id: 'tmdb-movie-123',
        title: 'Updated title',
        subtitle: '',
        url: '',
        category: 'Film',
        icon: Icons.movie,
        isTmdb: true,
        tmdbId: 123,
        mediaType: 'movie',
      ),
      streamUrl: 'https://www.youtube.com/watch?v=lmnopqrstuv',
      position: Duration(seconds: 15),
      duration: Duration(minutes: 2),
    );
    expect(await PlaybackHistoryService.positionFor(refreshed),
        const Duration(seconds: 42));
    await PlaybackHistoryService.save(refreshed);
    expect((await PlaybackHistoryService.load()), hasLength(1));
  });

  test('recovers older empty-URL entries and distinguishes TMDB types', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList('playback_history_v1', [
      jsonEncode({
        'media': {
          'id': 'tmdb-tv-123',
          'title': 'Show',
          'subtitle': '',
          'url': '',
          'category': 'Dizi',
          'icon': 'series',
          'type': 'series',
          'seasons': [],
        },
        'streamUrl': 'https://www.youtube.com/watch?v=abcdefghijk',
        'position': 25000,
        'duration': 120000,
      }),
    ]);
    final restored = (await PlaybackHistoryService.load()).single;
    expect(restored.media.url, isEmpty);
    expect(restored.mediaKey, 'tmdb:tv:123');
    const updatedShow = PlaybackHistoryEntry(
      media: DemoMedia(
        title: 'Updated show',
        subtitle: '',
        url: '',
        category: 'Dizi',
        icon: Icons.tv,
        isTmdb: true,
        tmdbId: 123,
        mediaType: 'tv',
      ),
      streamUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      position: Duration(seconds: 30),
      duration: Duration(minutes: 2),
    );
    expect(await PlaybackHistoryService.positionFor(updatedShow),
        const Duration(seconds: 25));
    await PlaybackHistoryService.save(updatedShow);
    expect(await PlaybackHistoryService.load(), hasLength(1));
    const movie = PlaybackHistoryEntry(
      media: DemoMedia(
        title: 'Movie',
        subtitle: '',
        url: '',
        category: 'Film',
        icon: Icons.movie,
        isTmdb: true,
        tmdbId: 123,
        mediaType: 'movie',
      ),
      streamUrl: 'https://www.youtube.com/watch?v=abcdefghijk',
      position: Duration(seconds: 10),
      duration: Duration(minutes: 2),
    );
    expect(restored.key, isNot(movie.key));
    await PlaybackHistoryService.save(movie);
    expect(await PlaybackHistoryService.load(), hasLength(2));
  });
}
