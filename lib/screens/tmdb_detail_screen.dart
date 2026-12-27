import 'package:flutter/material.dart';

import '../models/demo_media.dart';
import '../services/saved_media_service.dart';
import '../services/share_service.dart';
import '../services/tmdb_service.dart';
import '../widgets/comments_and_likes.dart';
import 'player_screen.dart';
import 'youtube_video_id.dart';

class TmdbDetailScreen extends StatefulWidget {
  const TmdbDetailScreen({
    required this.media,
    required this.isPrime,
    super.key,
  });

  final DemoMedia media;
  final bool isPrime;

  @override
  State<TmdbDetailScreen> createState() => _TmdbDetailScreenState();
}

class _TmdbDetailScreenState extends State<TmdbDetailScreen> {
  final _service = TmdbService();
  late Future<DemoMedia> _details;
  bool _isSaved = false;
  bool _loadingTrailer = false;
  String? _trailerKey;
  String? _trailerError;

  @override
  void initState() {
    super.initState();
    _details = _service.fetchDetails(widget.media);
    _loadSavedState();
  }

  Future<void> _loadSavedState() async {
    final saved = await SavedMediaService.contains(widget.media);
    if (!mounted) return;
    setState(() => _isSaved = saved);
  }

  Future<void> _toggleSaved() async {
    await SavedMediaService.setSaved(widget.media, !_isSaved);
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
        url: 'https://www.themoviedb.org/$section/${widget.media.tmdbId}',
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

  Future<void> _startTrailer() async {
    if (_loadingTrailer) return;
    setState(() {
      _loadingTrailer = true;
      _trailerError = null;
    });
    try {
      final key =
          _trailerKey ?? await _service.fetchYoutubeTrailer(widget.media);
      if (!mounted) return;
      if (key == null ||
          youtubeVideoIdFromUrl('https://www.youtube.com/watch?v=$key') ==
              null) {
        setState(() => _trailerError = 'Resmi YouTube fragmanı bulunamadı.');
        return;
      }
      setState(() => _trailerKey = key);
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            title: '${widget.media.title} · Fragman',
            streamUrl: 'https://www.youtube.com/watch?v=$key',
            isPrime: widget.isPrime,
          ),
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _trailerError = 'Fragman alınamadı: $error');
    } finally {
      if (mounted) setState(() => _loadingTrailer = false);
    }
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
          IconButton(
            tooltip: _isSaved ? 'Listemden çıkar' : 'Listeme kaydet',
            onPressed: _toggleSaved,
            icon: Icon(_isSaved ? Icons.bookmark : Icons.bookmark_border),
          ),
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
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: media.imageUrl == null
                      ? const SizedBox(
                          width: 220,
                          height: 320,
                          child: Icon(Icons.movie_outlined, size: 96),
                        )
                      : Image.network(
                          media.imageUrl!,
                          width: 220,
                          height: 320,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox(
                            width: 220,
                            height: 320,
                            child: Icon(Icons.movie_outlined, size: 96),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              Text(media.title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                '${media.voteAverage?.toStringAsFixed(1) ?? '—'} / 10  ·  '
                '${media.releaseDate ?? 'Tarih bilgisi yok'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Text(
                media.description?.isNotEmpty == true
                    ? media.description!
                    : 'Bu içerik için özet bulunmuyor.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadingTrailer ? null : _startTrailer,
                icon: _loadingTrailer
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow),
                label: const Text('Fragmanı İzle'),
              ),
              if (_trailerError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_trailerError!),
                ),
              const SizedBox(height: 20),
              CommentsAndLikes(
                key: ValueKey(
                  '${widget.media.mediaType}_${widget.media.tmdbId}',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
