import 'package:flutter/material.dart';

import '../models/demo_media.dart';
import '../screens/player_screen.dart';
import '../screens/tmdb_detail_screen.dart';
import '../services/remote_catalog_service.dart';
import '../services/tmdb_service.dart';

class TmdbCategorySection extends StatefulWidget {
  const TmdbCategorySection({
    required this.category,
    required this.isPrime,
    super.key,
  });

  final TmdbCategory category;
  final bool isPrime;

  @override
  State<TmdbCategorySection> createState() => _TmdbCategorySectionState();
}

class _TmdbCategorySectionState extends State<TmdbCategorySection> {
  final _controller = ScrollController();
  final _service = TmdbService();
  final _items = <DemoMedia>[];
  int _page = 1;
  int _totalPages = 1;
  bool _loading = false;
  Object? _error;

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
    if (_loading || (_items.isNotEmpty && _page >= _totalPages)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _service.fetchCategory(
        widget.category,
        page: _items.isEmpty ? 1 : _page + 1,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _totalPages = result.totalPages;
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
                widget.category.title,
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
          height: _items.isEmpty && !_loading && _error == null ? 72 : 254,
          child: _error != null && _items.isEmpty
              ? Center(
                  child: TextButton.icon(
                    onPressed: _loadNextPage,
                    icon: const Icon(Icons.refresh),
                    label: const Text('TMDB yüklenemedi · Yeniden dene'),
                  ),
                )
              : _loading && _items.isEmpty
                  ? const _PosterSkeletonList()
                  : _items.isEmpty
                      ? const Center(
                          child: Text('Bu kategoride şu anda içerik yok.'),
                        )
                  : ListView.separated(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  itemCount: _items.length + (_loading || _error != null ? 1 : 0),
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
                      return const SizedBox(
                        width: 60,
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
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
      appBar: AppBar(title: Text(widget.category.title)),
      body: _items.isEmpty && !_loading && _error == null
          ? const Center(child: Text('Bu kategoride şu anda içerik yok.'))
          : ListView.builder(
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

  @override
  void initState() {
    super.initState();
    _catalog = RemoteCatalogService.loadCatalog();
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
                  ? Center(
                      child: TextButton.icon(
                        onPressed: () => setState(
                          () => _catalog = RemoteCatalogService.loadCatalog(),
                        ),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Katalog yüklenemedi · Yeniden dene'),
                      ),
                    )
                  : snapshot.connectionState == ConnectionState.waiting
                      ? const _PosterSkeletonList()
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

class _PosterSkeletonList extends StatelessWidget {
  const _PosterSkeletonList();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Semantics(
      label: 'İçerikler yükleniyor',
      child: ExcludeSemantics(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, index) => SizedBox(
            width: 140,
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Container(color: color)),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(height: 10, color: color),
                        const SizedBox(height: 6),
                        Container(width: 72, height: 10, color: color),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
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
      child: Focus(
        onFocusChange: (value) => setState(() => _focused = value),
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
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _Poster(media: widget.media)),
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
    final imageUrl = media.imageUrl;
    if (imageUrl == null) {
      return Container(
        width: width,
        height: height,
        color: const Color(0xFF25283A),
        child: Icon(media.icon, size: 48, color: Colors.white54),
      );
    }
    return Image.network(
      imageUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: width,
        height: height,
        color: const Color(0xFF25283A),
        child: Icon(media.icon, size: 48, color: Colors.white54),
      ),
    );
  }
}
