import 'package:flutter/material.dart';

import '../models/demo_media.dart';
import '../services/saved_media_service.dart';
import '../services/share_service.dart';
import '../services/tmdb_service.dart';
import '../video/in_app_youtube_player.dart';
import '../widgets/comments_and_likes.dart';
import '../widgets/catalog_image.dart';
import 'player_screen.dart';

class TmdbDetailScreen extends StatefulWidget {
  const TmdbDetailScreen({
    required this.media,
    required this.isPrime,
    this.initiallySaved = false,
    this.onSetSaved,
    this.onPlay,
    super.key,
  });

  final DemoMedia media;
  final bool isPrime;
  final bool initiallySaved;
  final Future<void> Function(bool)? onSetSaved;
  final Future<void> Function(DemoMedia)? onPlay;

  @override
  State<TmdbDetailScreen> createState() => _TmdbDetailScreenState();
}

class _TmdbDetailScreenState extends State<TmdbDetailScreen> {
  final _service = TmdbService();
  late Future<DemoMedia> _details;
  Future<String?>? _trailer;
  bool _isSaved = false;
  int _seasonIndex = 0;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.initiallySaved;
    _details = widget.media.isTmdb
        ? _service.fetchDetails(widget.media)
        : Future.value(widget.media);
    if (widget.media.isTmdb) _loadSavedState();
  }

  Future<void> _loadSavedState() async {
    final saved = await SavedMediaService.contains(widget.media);
    if (!mounted) return;
    setState(() => _isSaved = saved);
  }

  Future<void> _toggleSaved() async {
    if (widget.media.isTmdb) {
      await SavedMediaService.setSaved(widget.media, !_isSaved);
    } else {
      await widget.onSetSaved?.call(!_isSaved);
    }
    if (mounted) setState(() => _isSaved = !_isSaved);
  }

  Future<void> _share() async {
    final section = widget.media.mediaType == 'tv' ? 'tv' : 'movie';
    final destination = await showModalBottomSheet<ShareDestination>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in const [
              (ShareDestination.whatsapp, 'WhatsApp'),
              (ShareDestination.telegram, 'Telegram'),
              (ShareDestination.sms, 'SMS'),
              (ShareDestination.system, 'Diğer uygulamalar'),
            ])
              ListTile(
                title: Text(option.$2),
                onTap: () => Navigator.pop(context, option.$1),
              ),
          ],
        ),
      ),
    );
    if (destination == null) return;
    try {
      final opened = await ShareService.shareMediaTo(
        destination: destination,
        title: widget.media.title,
        url: widget.media.url.isNotEmpty
            ? widget.media.url
            : 'https://www.themoviedb.org/$section/${widget.media.tmdbId}',
      );
      if (opened || !mounted) return;
    } on Exception catch (error) {
      debugPrint('Could not share media: $error');
      if (!mounted) return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Paylaşım menüsü açılamadı.')),
    );
  }

  void _startTrailer() {
    if (_trailer != null) return;
    setState(() => _trailer = _service.fetchYoutubeTrailer(widget.media));
  }

  @override
  void dispose() {
    _service.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.media.title, maxLines: 1),
        actions: [
          if (widget.media.isTmdb || widget.onSetSaved != null) IconButton(
            tooltip: _isSaved ? 'Listemden çıkar' : 'Listeme kaydet',
            onPressed: _toggleSaved,
            icon: Icon(_isSaved ? Icons.bookmark : Icons.bookmark_border),
          ),
          if (widget.media.url.isNotEmpty || widget.media.tmdbId != null)
            IconButton(
            tooltip: 'Paylaş',
            onPressed: _share,
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: FutureBuilder<DemoMedia>(
        future: _details,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('TMDB detayları yüklenemedi: ${snapshot.error}'),
                    TextButton(
                      onPressed: () => setState(
                        () => _details = _service.fetchDetails(widget.media),
                      ),
                      child: const Text('Yeniden dene'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final media = snapshot.data!;
          final hasEpisodes = media.seasons.any(
            (season) => season.episodes.any((episode) => episode.streamUrl.isNotEmpty),
          );
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (media.backdropPath != null && media.backdropPath!.isNotEmpty)
                CatalogImage(
                  title: media.title,
                  url: 'https://image.tmdb.org/t/p/w1280${media.backdropPath}',
                  height: 180,
                ),
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CatalogImage(
                    title: media.title,
                    url: media.imageUrl,
                    width: 220,
                    height: 320,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(media.title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                '${media.voteAverage?.toStringAsFixed(1) ?? '—'} / 10  ·  '
                '${media.releaseDate ?? media.year?.toString() ?? 'Tarih bilgisi yok'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Text(
                media.description?.isNotEmpty == true
                    ? media.description!
                    : 'Bu içerik için özet bulunmuyor.',
              ),
              if (media.cast.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Oyuncular: ${media.cast.join(', ')}'),
              ],
              const SizedBox(height: 16),
              if (hasEpisodes || media.url.isNotEmpty || media.isTmdb)
                FilledButton.icon(
                onPressed: hasEpisodes || (media.url.isNotEmpty && !media.isTrailer)
                    ? () => _playMedia(media)
                    : _startTrailer,
                icon: const Icon(Icons.play_arrow),
                label: Text(hasEpisodes || (media.url.isNotEmpty && !media.isTrailer)
                    ? 'İzle'
                    : 'Fragmanı İzle'),
              ),
              if (_trailer != null)
                FutureBuilder<String?>(
                  future: _trailer,
                  builder: (context, trailerSnapshot) {
                    if (trailerSnapshot.hasError) {
                      return Column(
                        children: [
                          const Text('Fragman alınamadı.'),
                          TextButton(
                            onPressed: () => setState(() {
                              _trailer = _service.fetchYoutubeTrailer(widget.media);
                            }),
                            child: const Text('Yeniden dene'),
                          ),
                        ],
                      );
                    }
                    if (trailerSnapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final key = trailerSnapshot.data;
                    if (key == null) {
                      return const Text('YouTube fragmanı bulunamadı.');
                    }
                    return InAppYoutubePlayer(
                      key: ValueKey(key),
                      videoId: key,
                    );
                  },
                ),
              if (media.isSeries) ...[
                const SizedBox(height: 24),
                Text('Bölümler', style: Theme.of(context).textTheme.titleLarge),
                if (media.seasons.isEmpty)
                  const Text('Bu dizi için bölüm bilgisi bulunmuyor.')
                else ...[
                  DropdownButton<int>(
                    value: _seasonIndex,
                    isExpanded: true,
                    items: [
                      for (var index = 0; index < media.seasons.length; index++)
                        DropdownMenuItem(
                          value: index,
                          child: Text(_seasonLabel(media.seasons[index])),
                        ),
                    ],
                    onChanged: (index) {
                      if (index != null) setState(() => _seasonIndex = index);
                    },
                  ),
                  if (media.seasons[_seasonIndex].episodes.isEmpty)
                    const Text('Bu sezonda bölüm bulunmuyor.'),
                  for (var index = 0;
                      index < media.seasons[_seasonIndex].episodes.length;
                      index++)
                    _episodeTile(media, _seasonIndex, index),
                ],
              ],
              const SizedBox(height: 20),
              CommentsAndLikes(
                key: ValueKey(
                  widget.media.id ??
                      '${widget.media.mediaType}_${widget.media.tmdbId ?? widget.media.url}',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _seasonLabel(DemoSeason season) =>
      season.title?.trim().isNotEmpty == true
          ? season.title!
          : '${season.number}. Sezon';

  void _playMedia(DemoMedia media) {
    widget.onPlay?.call(media);
    for (var season = 0; season < media.seasons.length; season++) {
      for (var episode = 0;
          episode < media.seasons[season].episodes.length;
          episode++) {
        if (media.seasons[season].episodes[episode].streamUrl.isNotEmpty) {
          _openEpisode(media, season, episode);
          return;
        }
      }
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlayerScreen(
        title: media.title,
        streamUrl: media.url,
        isPrime: widget.isPrime,
        media: media,
      ),
    ));
  }

  void _openEpisode(DemoMedia media, int seasonIndex, int episodeIndex) {
    final episode = media.seasons[seasonIndex].episodes[episodeIndex];
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlayerScreen(
        title: media.title,
        streamUrl: episode.streamUrl,
        isPrime: widget.isPrime,
        media: media,
        seasons: media.seasons,
        initialSeasonIndex: seasonIndex,
        initialEpisodeIndex: episodeIndex,
      ),
    ));
  }

  Widget _episodeTile(DemoMedia media, int seasonIndex, int episodeIndex) {
    final episode = media.seasons[seasonIndex].episodes[episodeIndex];
    final duration = episode.durationMinutes;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: CatalogImage(
          title: episode.title,
          url: episode.thumbnail,
          videoUrl: episode.streamUrl,
          width: 100,
          height: 56,
        ),
      ),
      title: Text('${episode.number}. ${episode.title}'),
      subtitle: Text([
        if (duration != null) '$duration dk',
        if (episode.streamUrl.isEmpty) 'Yayın bulunmuyor',
      ].join(' · ')),
      trailing: const Icon(Icons.play_circle_outline),
      enabled: episode.streamUrl.isNotEmpty,
      onTap: episode.streamUrl.isEmpty
          ? null
          : () => _openEpisode(media, seasonIndex, episodeIndex),
    );
  }
}
