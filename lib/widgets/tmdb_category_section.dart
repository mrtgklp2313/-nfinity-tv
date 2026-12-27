import 'package:flutter/material.dart';

import '../models/demo_media.dart';
import '../screens/player_screen.dart';
import '../screens/tmdb_detail_screen.dart';
import '../services/remote_catalog_service.dart';
import '../services/tmdb_service.dart';
import 'catalog_image.dart';

class TmdbCategorySection extends StatefulWidget {
  const TmdbCategorySection({
    required this.category,
    required this.isPrime,
    this.service,
    super.key,
  });

  final TmdbCategory category;
  final bool isPrime;
  final TmdbService? service;

  @override
  State<TmdbCategorySection> createState() => _TmdbCategorySectionState();
}

class _TmdbCategorySectionState extends State<TmdbCategorySection> {
  final _controller = ScrollController();
  late final _service = widget.service ?? TmdbService();
  final _items = <DemoMedia>[];
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;
  Object? _error;
  String? _title;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _loadNextPage();
  }

  void _onScroll() {
    if (_controller.position.extentAfter < 280) _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    if (_loading || _page >= _totalPages) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _service.fetchCategory(
        widget.category,
        page: _page + 1,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _totalPages = result.totalPages;
        _title = result.title;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    _service.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _title ?? widget.category.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TmdbCategoryScreen(
                    category: widget.category,
                    isPrime: widget.isPrime,
                  ),
                ),
              ),
              child: const Text('Tümünü Gör'),
            ),
          ],
        ),
        SizedBox(
          height: 254,
          child: _error != null && _items.isEmpty
              ? Center(
                  child: TextButton.icon(
                    onPressed: _loadNextPage,
                    icon: const Icon(Icons.refresh),
                    label: const Text('TMDB yüklenemedi · Yeniden dene'),
                  ),
                )
              : _loading && _items.isEmpty
                  ? const _PosterSkeletons()
                  : _items.isEmpty
                      ? const Center(
                          child: Text('Bu kategoride içerik bulunamadı.'),
                        )
                      : ListView.separated(
                          controller: _controller,
                          scrollDirection: Axis.horizontal,
                          itemCount:
                              _items.length + (_loading || _error != null ? 1 : 0),
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            if (index >= _items.length) {
                              if (_error != null) {
                                return IconButton(
                                  onPressed: _loadNextPage,
                                  icon: const Icon(Icons.refresh),
                                  tooltip: 'Sonraki sayfayı yükle',
                                );
                              }
                              return const _PosterSkeleton();
                            }
                            return _TmdbPosterCard(
                              media: _items[index],
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TmdbDetailScreen(
                                    media: _items[index],
                                    isPrime: widget.isPrime,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class TmdbCategoryScreen extends StatefulWidget {
  const TmdbCategoryScreen({
    required this.category,
    required this.isPrime,
    super.key,
  });

  final TmdbCategory category;
  final bool isPrime;

  @override
  State<TmdbCategoryScreen> createState() => _TmdbCategoryScreenState();
}

class _TmdbCategoryScreenState extends State<TmdbCategoryScreen> {
  final _controller = ScrollController();
  final _service = TmdbService();
  final _items = <DemoMedia>[];
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;
  Object? _error;
  String? _title;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _loadNextPage();
  }

  void _onScroll() {
    if (_controller.position.extentAfter < 400) _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    if (_loading || _page >= _totalPages) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _service.fetchCategory(
        widget.category,
        page: _page + 1,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _totalPages = result.totalPages;
        _title = result.title;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    _service.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title ?? widget.category.title)),
      body: ListView.builder(
        controller: _controller,
        itemCount: _items.length + (_loading || _error != null ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _items.length) {
            if (_error != null) {
              return Center(
                child: TextButton.icon(
                  onPressed: _loadNextPage,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Yüklenemedi · Yeniden dene'),
                ),
              );
            }
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return ListTile(
            leading: _Poster(media: _items[index], width: 54, height: 76),
            title: Text(_items[index].title),
            subtitle: Text(
              '${_items[index].year ?? ''}  •  ${_items[index].voteAverage?.toStringAsFixed(1) ?? '—'} ★',
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TmdbDetailScreen(
                  media: _items[index],
                  isPrime: widget.isPrime,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class PublicDomainSection extends StatefulWidget {
  const PublicDomainSection({required this.isPrime, super.key});

  final bool isPrime;

  @override
  State<PublicDomainSection> createState() => _PublicDomainSectionState();
}

class _PublicDomainSectionState extends State<PublicDomainSection> {
  late Future<List<DemoMedia>> _catalog;
  final _tmdb = TmdbService();

  @override
  void initState() {
    super.initState();
    _catalog = _loadCatalog();
  }

  Future<List<DemoMedia>> _loadCatalog() async {
    final catalog = await RemoteCatalogService.loadCatalog();
    return Future.wait(catalog.map((media) async {
      try {
        final englishTitle = media.title.split(' (').first.trim();
        var match = await _tmdb.searchMovie(englishTitle);
        if (match == null && englishTitle != media.title) {
          match = await _tmdb.searchMovie(media.title);
        }
        if (match == null) return media;
        return DemoMedia(
          title: media.title,
          subtitle: media.subtitle,
          url: media.url,
          category: media.category,
          icon: media.icon,
          id: media.id,
          description: media.description,
          poster: media.poster,
          type: media.type,
          year: media.year,
          isPrime: media.isPrime,
          isTrailer: media.isTrailer,
          tmdbId: match.tmdbId,
          posterPath: match.posterPath,
        );
      } catch (error) {
        debugPrint('TMDB poster lookup failed for ${media.title}: $error');
        return media;
      }
    }));
  }

  @override
  void dispose() {
    _tmdb.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DemoMedia>>(
      future: _catalog,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <DemoMedia>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Telifsiz Katalog',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(
              height: 254,
              child: snapshot.hasError
                  ? Center(child: Text('Katalog yüklenemedi: ${snapshot.error}'))
                  : snapshot.connectionState == ConnectionState.waiting
                      ? const _PosterSkeletons()
                      : items.isEmpty
                          ? const Center(child: Text('Katalog boş.'))
                          : ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (context, index) => _TmdbPosterCard(
                            media: items[index],
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PlayerScreen(
                                  title: items[index].title,
                                  streamUrl: items[index].url,
                                  isPrime: widget.isPrime,
                                ),
                              ),
                            ),
                          ),
                        ),
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

class _PosterSkeletons extends StatelessWidget {
  const _PosterSkeletons();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'İçerikler yükleniyor',
      child: ExcludeSemantics(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, __) => const _PosterSkeleton(),
        ),
      ),
    );
  }
}

class _PosterSkeleton extends StatelessWidget {
  const _PosterSkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return SizedBox(
      width: 140,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(width: 100, height: 12, color: color),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _TmdbPosterCard extends StatefulWidget {
  const _TmdbPosterCard({required this.media, required this.onTap});

  final DemoMedia media;
  final VoidCallback onTap;

  @override
  State<_TmdbPosterCard> createState() => _TmdbPosterCardState();
}

class _TmdbPosterCardState extends State<_TmdbPosterCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: _focused
                ? Theme.of(context).colorScheme.primary
                : Colors.transparent,
            width: 2,
          ),
        ),
        child: InkWell(
          onFocusChange: (value) => setState(() => _focused = value),
          onTap: widget.onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _Poster(media: widget.media),
                    if (widget.media.voteAverage != null)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Text(
                              '★ ${widget.media.voteAverage!.toStringAsFixed(1)}',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  widget.media.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({
    required this.media,
    this.width,
    this.height,
  });

  final DemoMedia media;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return CatalogImage(
      title: media.title,
      url: media.imageUrl,
      width: width,
      height: height,
    );
  }
}
