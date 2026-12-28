import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/demo_media.dart';
import '../services/admin_service.dart';
import '../services/app_update_service.dart';
import '../services/playback_history_service.dart';
import '../services/remote_catalog_service.dart';
import '../services/saved_media_service.dart';
import '../services/share_service.dart';
import '../services/tmdb_service.dart';
import '../widgets/comments_and_likes.dart';
import '../widgets/catalog_image.dart';
import '../widgets/infinity_logo.dart';
import '../widgets/tmdb_category_section.dart';
import 'device_link_screen.dart';
import 'admin_screen.dart';
import 'player_screen.dart';
import 'prime_screen.dart';
import 'tmdb_detail_screen.dart';

String _homeMediaKey(DemoMedia media) =>
    media.id?.isNotEmpty == true
        ? media.id!
        : media.url.isNotEmpty
            ? media.url
            : '${media.type}:${media.title.toLowerCase()}';

Map<String, Object?> _homeMediaJson(DemoMedia media) => {
      if (media.id != null) 'id': media.id,
      'title': media.title,
      'subtitle': media.subtitle,
      'url': media.url,
      'category': media.category,
      'icon': media.isSeries ? 'series' : 'movie',
      if (media.description != null) 'description': media.description,
      if (media.poster != null) 'poster': media.poster,
      'type': media.type,
      if (media.year != null) 'year': media.year,
      'is_prime': media.isPrime,
      'is_trailer': media.isTrailer,
      if (media.seasons.isNotEmpty)
        'seasons': [
          for (final season in media.seasons)
            {
              'number': season.number,
              if (season.title != null) 'title': season.title,
              'episodes': [
                for (final episode in season.episodes)
                  {
                    'number': episode.number,
                    'title': episode.title,
                    'stream_url': episode.streamUrl,
                    if (episode.thumbnail != null)
                      'thumbnail': episode.thumbnail,
                    if (episode.durationMinutes != null)
                      'duration_minutes': episode.durationMinutes,
                  },
              ],
            },
        ],
    };

DemoMedia _adminDemoMedia(AdminMedia media) =>
    DemoMedia.fromJson(media.toCatalogJson());

bool _matchesHomeGenre(
  int category,
  String title,
  String mediaCategory,
  String? description,
) {
  final searchable =
      '$title $mediaCategory ${description ?? ''}'.toLowerCase();
  final terms = switch (category) {
    3 => const ['aksiyon', 'action'],
    4 => const ['animasyon', 'çizgi film', 'animation'],
    5 => const ['bilim kurgu', 'science fiction', 'sci-fi'],
    _ => const <String>[],
  };
  return terms.any(searchable.contains);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const _recentlyPlayedKey = 'home_recently_played_v1';
  static const _homeWatchlistKey = 'home_saved_catalog_media_v1';
  late final TabController _tabs;
  bool _isPrime = false;
  BannerAd? _bannerAd;
  bool _bannerLoading = false;
  int _savedRevision = 0;
  List<AdminMedia> _adminMedia = [];
  List<DemoMedia> _recentlyPlayed = [];
  List<PlaybackHistoryEntry> _continueWatching = [];
  int _historyLoadGeneration = 0;
  List<DemoMedia> _homeWatchlist = [];
  String _announcement = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(_onTabChanged);
    _loadPrime();
    _loadAdmin();
    _loadRecentlyPlayed();
    PlaybackHistoryService.revision.addListener(_loadPlaybackHistory);
    _loadPlaybackHistory();
    _checkForUpdate();
  }

  Future<void> _loadPlaybackHistory() async {
    final generation = ++_historyLoadGeneration;
    try {
      final entries = await PlaybackHistoryService.load();
      if (!mounted || generation != _historyLoadGeneration) return;
      final seen = <String>{};
      setState(() => _continueWatching = entries
          .where((entry) => seen.add(entry.mediaKey))
          .take(10)
          .toList());
    } on Object catch (error) {
      debugPrint('Could not load playback history: $error');
    }
  }

  Future<void> _loadRecentlyPlayed() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final recent = _readHomeMedia(preferences.getStringList(_recentlyPlayedKey));
      final saved = _readHomeMedia(preferences.getStringList(_homeWatchlistKey));
      if (mounted) {
        setState(() {
          _recentlyPlayed = recent;
          _homeWatchlist = saved;
        });
      }
    } on Exception catch (error) {
      debugPrint('Could not load recently played media: $error');
    }
  }

  List<DemoMedia> _readHomeMedia(List<String>? encoded) {
    final media = <DemoMedia>[];
    for (final entry in encoded ?? const <String>[]) {
      try {
        media.add(DemoMedia.fromJson(jsonDecode(entry)));
      } on Object {
        // Ignore stale or malformed local entries.
      }
    }
    return media;
  }

  Future<void> _recordRecentlyPlayed(DemoMedia media) async {
    final recent = [
      media,
      ..._recentlyPlayed.where((item) => _homeMediaKey(item) != _homeMediaKey(media)),
    ].take(10).toList(growable: false);
    if (mounted) setState(() => _recentlyPlayed = recent);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(
        _recentlyPlayedKey,
        recent.map((item) => jsonEncode(_homeMediaJson(item))).toList(),
      );
    } on Exception catch (error) {
      debugPrint('Could not save recently played media: $error');
    }
  }

  Future<void> _setHomeSaved(DemoMedia media, bool saved) async {
    final key = _homeMediaKey(media);
    final updated = _homeWatchlist
        .where((item) => _homeMediaKey(item) != key)
        .toList();
    if (saved) updated.insert(0, media);
    if (mounted) setState(() => _homeWatchlist = updated);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(
        _homeWatchlistKey,
        updated.map((item) => jsonEncode(_homeMediaJson(item))).toList(),
      );
    } on Exception catch (error) {
      debugPrint('Could not update home watchlist: $error');
    }
  }

  Future<void> _loadAdmin() async {
    try {
      final media = await AdminService.loadMedia();
      final announcement = await AdminService.loadAnnouncement();
      if (mounted) {
        setState(() {
          _adminMedia = media;
          _announcement = announcement;
        });
      }
    } catch (error) {
      debugPrint('Could not load local admin content: $error');
    }
  }

  Future<void> _openAdmin() async {
    final allowed = await showAdminPinPrompt(context);
    if (!mounted || !allowed) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AdminScreen()),
    );
    if (mounted) await _loadAdmin();
  }

  void _onTabChanged() {
    if ((_tabs.index == 0 || _tabs.index == 2) && !_tabs.indexIsChanging) {
      setState(() => _savedRevision++);
    }
  }

  void _openDeviceLink() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DeviceLinkScreen()),
    );
  }

  Future<void> _loadPrime() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _isPrime = prefs.getBool('isPrime') ?? false;
    });
  }

  Future<void> _openPrime() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const PrimeScreen()),
    );
    if (changed == true) await _loadPrime();
  }

  Future<void> _shareApp() async {
    try {
      await ShareService.shareApp();
    } on PlatformException catch (error) {
      debugPrint('Could not share app: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paylaşım menüsü açılamadı.')),
      );
    }
  }
  Future<void> _checkForUpdate() async {
    try {
      final update = await AppUpdateService.checkForUpdate();
      if (!mounted || update == null) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Yeni sürüm: ${update.version}'),
          content: Text(
            update.releaseNotes.isEmpty
                ? 'Infinity TV için yeni bir sürüm mevcut.'
                : update.releaseNotes,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Daha sonra'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                final opened = await launchUrl(
                  update.downloadUrl,
                  mode: LaunchMode.externalApplication,
                );
                if (!opened && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('İndirme bağlantısı açılamadı.'),
                    ),
                  );
                }
              },
              child: const Text('Güncellemeyi indir'),
            ),
          ],
        ),
      );
    } on Exception catch (error) {
      debugPrint('Could not check for app updates: $error');
    }
  }

  void _loadBanner() {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS) ||
        _isPrime ||
        _bannerAd != null ||
        _bannerLoading) {
      return;
    }
    _bannerLoading = true;
    final ad = BannerAd(
      size: AdSize.banner,
      adUnitId: 'ca-app-pub-3940256099942544/6300978111',
      listener: BannerAdListener(
        onAdLoaded: (loadedAd) {
          _bannerLoading = false;
          if (mounted && loadedAd is BannerAd) {
            setState(() => _bannerAd = loadedAd);
          } else {
            loadedAd.dispose();
          }
        },
        onAdFailedToLoad: (failedAd, _) {
          _bannerLoading = false;
          failedAd.dispose();
        },
      ),
      request: const AdRequest(),
    );
    ad.load();
  }

  @override
  void dispose() {
    PlaybackHistoryService.revision.removeListener(_loadPlaybackHistory);
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadBanner();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const InfinityLogo(),
        actions: [
          IconButton(
            tooltip: 'Cihazı eşleştir',
            onPressed: _openDeviceLink,
            icon: const Icon(Icons.devices),
          ),
          IconButton(
            tooltip: _isPrime ? 'Prime' : 'Prime ol',
            onPressed: _openPrime,
            icon: Icon(_isPrime ? Icons.workspace_premium : Icons.diamond_outlined),
          ),
          IconButton(
            tooltip: 'Ayarlar',
            onPressed: () => _showSettings(context),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight),
          child: FocusTraversalGroup(
            child: TabBar(
              controller: _tabs,
              overlayColor: const WidgetStatePropertyAll(
                Color(0x336C63FF),
              ),
              tabs: const [
                Tab(text: 'Keşfet'),
                Tab(text: 'Yakında Çıkacaklar'),
                Tab(text: 'Sonra İzle'),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _DiscoverTab(
                  isPrime: _isPrime,
                  savedRevision: _savedRevision,
                  adminMedia: _adminMedia,
                  recentlyPlayed: _continueWatching,
                  homeWatchlist: _homeWatchlist,
                  onPlayMedia: _recordRecentlyPlayed,
                  onSetHomeSaved: _setHomeSaved,
                  announcement: _announcement,
                ),
                _ComingSoonTab(isPrime: _isPrime),
                _WatchLaterTab(
                  key: ValueKey(_savedRevision),
                  isPrime: _isPrime,
                  homeWatchlist: _homeWatchlist,
                  onRemoveHomeMedia: (media) =>
                      _setHomeSaved(media, false),
                ),
              ],
            ),
          ),
          if (!_isPrime && _bannerAd != null)
            SafeArea(
              top: false,
              child: SizedBox(
                width: _bannerAd!.size.width.toDouble(),
                height: _bannerAd!.size.height.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              ),
            ),
        ],
      ),
    );
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const InfinityLogo(),
                subtitle: const Text('Sürüm 1.0.0'),
                onLongPress: () {
                  Navigator.of(sheetContext).pop();
                  _openAdmin();
                },
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Yönetici Paneli (Admin)'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openAdmin();
                },
              ),
              ListTile(
                leading: const Icon(Icons.devices),
                title: const Text('Cihazı eşleştir'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openDeviceLink();
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_outlined),
                title: const Text('Uygulamayı Paylaş'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _shareApp();
                },
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Gizlilik Politikası'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Gizlilik Politikası'),
                      content: const SingleChildScrollView(
                        child: Text(
                          'Kaydedilen içerikler, yönetici ayarları ve PIN bu '
                          'cihazda saklanır. Uygulama verilerini silmek bu '
                          'bilgileri de siler.\n\n'
                          'Katalog, afiş, video, güncelleme ve reklam istekleri '
                          'GitHub, içerik sağlayıcıları, YouTube ve Google '
                          'AdMob gibi üçüncü taraf hizmetlere iletilebilir. '
                          'Bu hizmetler bağlantı ve cihaz bilgilerini kendi '
                          'gizlilik politikalarına göre işleyebilir.\n\n'
                          'Paylaşım işlemi yalnızca siz seçtiğinizde diğer '
                          'uygulamaları kullanır.',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () async {
                            final opened = await launchUrl(
                              Uri.parse(
                                'https://mrtgklp2313.github.io/-nfinity-tv/privacy-policy.html',
                              ),
                              mode: LaunchMode.externalApplication,
                            );
                            if (!opened && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Gizlilik politikası açılamadı.'),
                                ),
                              );
                            }
                          },
                          child: const Text('Politikayı web sitesinde aç'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: const Text('Kapat'),
                        ),
                      ],
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.report_outlined),
                title: const Text('Şikayet / Rapor Bildir'),
                subtitle: const Text('E-posta ile geri bildirim gönder'),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final uri = Uri(
                    scheme: 'mailto',
                    path: 'destek@infinitytv.example',
                    queryParameters: {
                      'subject': 'Infinity TV - Şikayet / Rapor',
                      'body': 'Lütfen bildirmek istediğiniz içeriği açıklayın:',
                    },
                  );
                  await launchUrl(uri);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscoverTab extends StatefulWidget {
  const _DiscoverTab({
    required this.isPrime,
    required this.savedRevision,
    required this.adminMedia,
    required this.recentlyPlayed,
    required this.homeWatchlist,
    required this.onPlayMedia,
    required this.onSetHomeSaved,
    required this.announcement,
  });
  final bool isPrime;
  final int savedRevision;
  final List<AdminMedia> adminMedia;
  final List<PlaybackHistoryEntry> recentlyPlayed;
  final List<DemoMedia> homeWatchlist;
  final Future<void> Function(DemoMedia media) onPlayMedia;
  final Future<void> Function(DemoMedia media, bool saved) onSetHomeSaved;
  final String announcement;

  @override
  State<_DiscoverTab> createState() => _DiscoverTabState();
}

class _DiscoverTabState extends State<_DiscoverTab> {
  int _refreshToken = 0;
  int _selectedCategory = 0;
  final _searchController = TextEditingController();
  final _searchService = TmdbService();
  Future<List<DemoMedia>>? _searchResult;
  String _searchQuery = '';
  List<DemoMedia> _remoteMedia = [];
  bool _remoteLoading = true;
  Object? _remoteError;

  @override
  void initState() {
    super.initState();
    _loadRemoteCatalog();
  }

  Future<void> _loadRemoteCatalog() async {
    try {
      final media = await RemoteCatalogService.loadCatalog();
      if (!mounted) return;
      setState(() {
        _remoteMedia = media;
        _remoteLoading = false;
        _remoteError = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _remoteLoading = false;
        _remoteError = error;
      });
    }
  }

  static const _filters = [
    'Tümü',
    'Filmler',
    'Diziler',
    'Aksiyon',
    'Animasyon',
    'Bilim Kurgu',
    'Yakında',
  ];
  static const _localMovies = TmdbCategory(
    id: 'local_movies',
    title: 'Yerli Filmler',
    path: '/discover/movie',
    parameters: {'with_origin_country': 'TR', 'sort_by': 'popularity.desc'},
  );
  static const _foreignMovies = TmdbCategory(
    id: 'foreign_movies',
    title: 'Yabancı Filmler · İngilizce',
    path: '/discover/movie',
    parameters: {'with_original_language': 'en', 'sort_by': 'popularity.desc'},
  );
  static const _actionMovies = TmdbCategory(
    id: 'action_movies',
    title: 'Aksiyon',
    path: '/discover/movie',
    parameters: {'with_genres': '28', 'sort_by': 'popularity.desc'},
  );
  static const _animationMovies = TmdbCategory(
    id: 'animation_movies',
    title: 'Animasyon',
    path: '/discover/movie',
    parameters: {'with_genres': '16', 'sort_by': 'popularity.desc'},
  );
  static const _scienceFictionMovies = TmdbCategory(
    id: 'science_fiction_movies',
    title: 'Bilim Kurgu',
    path: '/discover/movie',
    parameters: {'with_genres': '878', 'sort_by': 'popularity.desc'},
  );

  List<TmdbCategory> get _categories => switch (_selectedCategory) {
        1 => [
            TmdbCategory.homeCategories[0],
            _localMovies,
            _foreignMovies,
            TmdbCategory.homeCategories[6],
            TmdbCategory.homeCategories[7],
          ],
        2 => [
            TmdbCategory.homeCategories[2],
            TmdbCategory.homeCategories[3],
          ],
        3 => [_actionMovies],
        4 => [_animationMovies],
        5 => [_scienceFictionMovies],
        6 => [TmdbCategory.homeCategories[1]],
        _ => TmdbCategory.homeCategories,
      };

  Future<void> _refreshCatalog() async {
    TmdbService.invalidateCache();
    setState(() => _refreshToken++);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchService.close();
    super.dispose();
  }

  void _search() {
    final query = _searchController.text.trim();
    setState(() {
      _searchQuery = query;
      _searchResult = query.length < 2
          ? null
          : _searchService.searchCatalog(query);
    });
  }

  bool _isHomeSaved(DemoMedia media) =>
      widget.homeWatchlist.any((item) => _homeMediaKey(item) == _homeMediaKey(media));

  @override
  Widget build(BuildContext context) {
    final featured = widget.adminMedia.where((item) => item.featured).toList();
    final adminMedia = widget.adminMedia.where((item) {
      final matchesCategory = _selectedCategory == 0 ||
          switch (_selectedCategory) {
            1 => !item.isSeries,
            2 => item.isSeries,
            3 => _matchesHomeGenre(
                _selectedCategory, item.title, item.category, item.description,
              ),
            4 => _matchesHomeGenre(
                _selectedCategory, item.title, item.category, item.description,
              ),
            5 => _matchesHomeGenre(
                _selectedCategory, item.title, item.category, item.description,
              ),
            6 => item.category.toLowerCase().contains('yakında'),
            _ => true,
          };
      final matchesQuery = _searchQuery.isEmpty ||
          item.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          item.category.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesCategory && matchesQuery;
    }).toList();
    final remoteMedia = _remoteMedia.where((item) {
      final matchesCategory = switch (_selectedCategory) {
        1 => !item.isSeries,
        2 => item.isSeries,
        3 => _matchesHomeGenre(
            _selectedCategory, item.title, item.category, item.description,
          ),
        4 => _matchesHomeGenre(
            _selectedCategory, item.title, item.category, item.description,
          ),
        5 => _matchesHomeGenre(
            _selectedCategory, item.title, item.category, item.description,
          ),
        6 => item.category.toLowerCase().contains('yakında'),
        _ => true,
      };
      final query = _searchQuery.toLowerCase();
      final matchesQuery = query.isEmpty ||
          item.title.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query) ||
          (item.description?.toLowerCase().contains(query) ?? false);
      return matchesCategory && matchesQuery;
    }).toList();
    final fullLengthMedia = remoteMedia.where((item) =>
        !item.isTrailer && !item.isPrime &&
        (item.url.isNotEmpty ||
            item.seasons.any((season) =>
                season.episodes.any((episode) => episode.streamUrl.isNotEmpty))))
        .toList();
    return RefreshIndicator(
      onRefresh: _refreshCatalog,
      child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.announcement.isNotEmpty) ...[
              Card(
                child: ListTile(
                  leading: const Icon(Icons.campaign_outlined),
                  title: Text(widget.announcement),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (featured.isNotEmpty)
              _AdminMediaTile(
                media: featured.last,
                isPrime: widget.isPrime,
                featured: true,
                onPlayMedia: widget.onPlayMedia,
                saved: _isHomeSaved(_adminDemoMedia(featured.last)),
                onToggleSaved: (saved) =>
                    widget.onSetHomeSaved(_adminDemoMedia(featured.last), saved),
              )
            else if (_remoteMedia.isNotEmpty)
              _RemoteFeaturedHero(
                media: _remoteMedia.first,
                isPrime: widget.isPrime,
                saved: _isHomeSaved(_remoteMedia.first),
                onPlayMedia: widget.onPlayMedia,
                onToggleSaved: (saved) =>
                    widget.onSetHomeSaved(_remoteMedia.first, saved),
              )
            else if (_remoteLoading)
              const SizedBox(
                height: 260,
                child: Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Öne çıkan yükleniyor',
                  ),
                ),
              )
            else
              _FeaturedHero(
                key: ValueKey('hero_$_refreshToken'),
                isPrime: widget.isPrime,
                savedRevision: widget.savedRevision,
              ),
            const SizedBox(height: 20),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'Katalogda film veya dizi ara',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Ara',
                  onPressed: _search,
                  icon: const Icon(Icons.arrow_forward),
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            if (_searchQuery.length == 1)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Aramak için en az 2 karakter yazın.'),
              ),
            if (_searchResult != null)
              FutureBuilder<List<DemoMedia>>(
                future: _searchResult,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final results = snapshot.data ?? const <DemoMedia>[];
                  if (snapshot.hasError || results.isEmpty) {
                    if (remoteMedia.isNotEmpty || adminMedia.isNotEmpty) {
                      return const SizedBox.shrink();
                    }
                    return const ListTile(
                      leading: Icon(Icons.search_off),
                      title: Text('Eşleşen içerik bulunamadı.'),
                    );
                  }
                  return Column(
                    children: [
                      for (final result in results)
                        Card(
                          child: ListTile(
                            leading: CatalogImage(
                              title: result.title,
                              url: result.imageUrl,
                              width: 48,
                              height: 68,
                            ),
                            title: Text(result.title),
                            subtitle: Text(
                              '${result.year ?? ''} · ${result.category}',
                            ),
                            trailing: const Icon(Icons.info_outline),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => TmdbDetailScreen(
                                  media: result,
                                  isPrime: widget.isPrime,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            if (widget.recentlyPlayed.isNotEmpty) ...[
              const SizedBox(height: 20),
              _RecentlyPlayedRow(
                media: widget.recentlyPlayed,
                isPrime: widget.isPrime,
              ),
            ],
            const SizedBox(height: 20),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: FocusTraversalGroup(
                child: Row(
                  children: [
                    for (var index = 0; index < _filters.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(_filters[index]),
                          selected: _selectedCategory == index,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = index),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (fullLengthMedia.isNotEmpty)
              _RemoteMediaRow(
                category: 'Tam Bölüm & Film İzle (Ücretsiz)',
                media: fullLengthMedia,
                isPrime: widget.isPrime,
                onPlay: widget.onPlayMedia,
                homeWatchlist: widget.homeWatchlist,
                onSetHomeSaved: widget.onSetHomeSaved,
              ),
            if (_selectedCategory == 0)
              for (final category in TmdbCategory.turkishShowcase)
                TmdbCategorySection(
                  key: ValueKey('${category.id}_showcase_$_refreshToken'),
                  category: category,
                  isPrime: widget.isPrime,
                ),
            for (final category in adminMedia.map((item) => item.category).toSet())
              _AdminMediaRow(
                category: category,
                media: adminMedia
                    .where((item) => item.category == category)
                    .toList(),
                isPrime: widget.isPrime,
                onPlay: widget.onPlayMedia,
                homeWatchlist: widget.homeWatchlist,
                onSetHomeSaved: widget.onSetHomeSaved,
              ),
            for (final category in remoteMedia.map((item) => item.category).toSet())
              ...[
                _RemoteMediaRow(
                  category: category,
                  media: remoteMedia
                      .where((item) => item.category == category)
                      .toList(),
                  isPrime: widget.isPrime,
                  onPlay: widget.onPlayMedia,
                  homeWatchlist: widget.homeWatchlist,
                  onSetHomeSaved: widget.onSetHomeSaved,
                ),
                for (final tmdbCategory in _categories.where(
                  (item) => item.title == category,
                ))
                  TmdbCategorySection(
                    key: ValueKey('${tmdbCategory.id}_$_refreshToken'),
                    category: tmdbCategory,
                    isPrime: widget.isPrime,
                  ),
              ],
            if (_remoteError != null && _remoteMedia.isEmpty)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: const Text('Uzak katalog yüklenemedi.'),
                  trailing: IconButton(
                    tooltip: 'Yeniden dene',
                    onPressed: () {
                      setState(() => _remoteLoading = true);
                      _loadRemoteCatalog();
                    },
                    icon: const Icon(Icons.refresh),
                  ),
                ),
              ),
            Text(
              'This product uses the TMDB API but is not endorsed or certified by TMDB.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
            ),
            const SizedBox(height: 16),
            for (final category in _categories.where(
              (item) => !remoteMedia.any((remote) => remote.category == item.title),
            ))
              TmdbCategorySection(
                key: ValueKey('${category.id}_$_refreshToken'),
                category: category,
                isPrime: widget.isPrime,
              ),
            if (_selectedCategory == 0) ...[
              const SizedBox(height: 16),
              const CommentsAndLikes(),
            ],
          ],
      ),
    );
  }
}

class _RemoteFeaturedHero extends StatelessWidget {
  const _RemoteFeaturedHero({
    required this.media,
    required this.isPrime,
    required this.saved,
    required this.onPlayMedia,
    required this.onToggleSaved,
  });

  final DemoMedia media;
  final bool isPrime;
  final bool saved;
  final Future<void> Function(DemoMedia media) onPlayMedia;
  final ValueChanged<bool> onToggleSaved;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 280),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CatalogImage(
                title: media.title,
                url: media.imageUrl,
                alignment: Alignment.topCenter,
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.black.withValues(alpha: 0.94),
                      Colors.black.withValues(alpha: 0.5),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ÖNE ÇIKAN · ${media.isSeries ? 'DİZİ' : 'FİLM'}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    media.title,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  if (media.description?.isNotEmpty == true) ...[
                    const SizedBox(height: 8),
                    Text(
                      media.description!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _openCatalogMedia(
                          context,
                          media,
                          isPrime: isPrime,
                          onPlay: onPlayMedia,
                        ),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(media.isSeries ? 'Bölümleri Gör' : 'İzle'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => onToggleSaved(!saved),
                        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                        label: Text(saved ? 'Listemden çıkar' : 'Sonra İzle'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoteMediaRow extends StatelessWidget {
  const _RemoteMediaRow({
    required this.category,
    required this.media,
    required this.isPrime,
    required this.onPlay,
    required this.homeWatchlist,
    required this.onSetHomeSaved,
  });

  final String category;
  final List<DemoMedia> media;
  final bool isPrime;
  final Future<void> Function(DemoMedia media) onPlay;
  final List<DemoMedia> homeWatchlist;
  final Future<void> Function(DemoMedia media, bool saved) onSetHomeSaved;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(category, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        SizedBox(
          height: 224,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: media.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = media[index];
              final saved = homeWatchlist.any(
                (savedItem) =>
                    _homeMediaKey(savedItem) == _homeMediaKey(item),
              );
              return SizedBox(
                width: 144,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            InkWell(
                              onTap: () => _openCatalogMedia(
                                context,
                                item,
                                isPrime: isPrime,
                                onPlay: onPlay,
                                showDetails: true,
                                saved: saved,
                                onSetSaved: (value) => onSetHomeSaved(item, value),
                              ),
                              child: CatalogImage(
                                title: item.title,
                                url: item.imageUrl,
                              ),
                            ),
                            Align(
                              alignment: Alignment.topRight,
                              child: IconButton(
                                tooltip: saved ? 'Listemden çıkar' : 'Sonra İzle',
                                onPressed: () =>
                                    onSetHomeSaved(item, !saved),
                                icon: Icon(
                                  saved
                                      ? Icons.bookmark
                                      : Icons.bookmark_border,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => _openCatalogMedia(
                          context,
                          item,
                          isPrime: isPrime,
                          onPlay: onPlay,
                          showDetails: true,
                          saved: saved,
                          onSetSaved: (value) => onSetHomeSaved(item, value),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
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

class _AdminMediaTile extends StatelessWidget {
  const _AdminMediaTile({
    required this.media,
    required this.isPrime,
    required this.onPlayMedia,
    required this.saved,
    required this.onToggleSaved,
    this.featured = false,
  });

  final AdminMedia media;
  final bool isPrime;
  final Future<void> Function(DemoMedia media) onPlayMedia;
  final bool saved;
  final ValueChanged<bool> onToggleSaved;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    if (featured) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 280),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest),
          child: Stack(
            children: [
              Positioned.fill(
                child: CatalogImage(
                  title: media.title,
                  url: media.poster,
                  videoUrl: media.url,
                ),
              ),
              Positioned.fill(child: Container(color: Colors.black.withValues(alpha: 0.7))),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ÖNE ÇIKAN'),
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        tooltip: saved ? 'Listemden çıkar' : 'Sonra İzle',
                        onPressed: () => onToggleSaved(!saved),
                        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(media.title, style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    Text(media.description, maxLines: 3, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _play(context),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(media.isSeries ? 'Bölümleri Gör' : 'İzle'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: ListTile(
        leading: CatalogImage(
          title: media.title,
          url: media.poster,
          videoUrl: media.url,
          width: 48,
          height: 68,
        ),
        title: Text(media.title),
        subtitle: Text(
          '${media.category} · ${media.isSeries ? 'Dizi' : 'Film'}'
          '${media.description.isEmpty ? '' : '\n${media.description}'}',
        ),
        isThreeLine: media.description.isNotEmpty,
        trailing: IconButton(
          tooltip: saved ? 'Listemden çıkar' : 'Sonra İzle',
          onPressed: () => onToggleSaved(!saved),
          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
        ),
        onTap: () => _play(context),
      ),
    );
  }

  void _play(BuildContext context) {
    _openCatalogMedia(
      context,
      _adminDemoMedia(media),
      isPrime: isPrime,
      onPlay: onPlayMedia,
    );
  }
}

void _openCatalogMedia(
  BuildContext context,
  DemoMedia media, {
  required bool isPrime,
  required Future<void> Function(DemoMedia media) onPlay,
  bool showDetails = false,
  bool saved = false,
  Future<void> Function(bool)? onSetSaved,
}) {
  if (showDetails || media.isSeries || media.url.isEmpty || media.isTrailer) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TmdbDetailScreen(
          media: media,
          isPrime: isPrime,
          initiallySaved: saved,
          onSetSaved: onSetSaved,
          onPlay: onPlay,
        ),
      ),
    );
    return;
  }
  onPlay(media);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlayerScreen(
        title: media.title,
        streamUrl: media.url,
        isPrime: isPrime,
        media: media,
      ),
    ),
  );
}

class _AdminMediaRow extends StatelessWidget {
  const _AdminMediaRow({
    required this.category,
    required this.media,
    required this.isPrime,
    required this.onPlay,
    required this.homeWatchlist,
    required this.onSetHomeSaved,
  });

  final String category;
  final List<AdminMedia> media;
  final bool isPrime;
  final Future<void> Function(DemoMedia media) onPlay;
  final List<DemoMedia> homeWatchlist;
  final Future<void> Function(DemoMedia media, bool saved) onSetHomeSaved;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(category, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        SizedBox(
          height: 224,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: media.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = media[index];
              final demoMedia = _adminDemoMedia(item);
              final saved = homeWatchlist.any(
                (savedItem) =>
                    _homeMediaKey(savedItem) == _homeMediaKey(demoMedia),
              );
              return SizedBox(
                width: 144,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              InkWell(
                                onTap: () => _openCatalogMedia(
                                  context,
                                  demoMedia,
                                  isPrime: isPrime,
                                  onPlay: onPlay,
                                ),
                                child: CatalogImage(
                                  title: item.title,
                                  url: item.poster,
                                  videoUrl: item.url,
                                ),
                              ),
                              Align(
                                alignment: Alignment.topRight,
                                child: IconButton(
                                  tooltip: saved
                                      ? 'Listemden çıkar'
                                      : 'Sonra İzle',
                                  onPressed: () =>
                                      onSetHomeSaved(demoMedia, !saved),
                                  icon: Icon(
                                    saved
                                        ? Icons.bookmark
                                        : Icons.bookmark_border,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => _openCatalogMedia(
                            context,
                            demoMedia,
                            isPrime: isPrime,
                            onPlay: onPlay,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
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

class _RecentlyPlayedRow extends StatelessWidget {
  const _RecentlyPlayedRow({
    required this.media,
    required this.isPrime,
  });

  final List<PlaybackHistoryEntry> media;
  final bool isPrime;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Devam Et',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 206,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: media.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final entry = media[index];
              final item = entry.media;
              return SizedBox(
                width: 144,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      var seasonIndex = 0;
                      var episodeIndex = 0;
                      if (entry.seasonNumber != null) {
                        seasonIndex = item.seasons.indexWhere(
                          (season) => season.number == entry.seasonNumber,
                        );
                        if (seasonIndex < 0) return;
                        episodeIndex = item.seasons[seasonIndex].episodes.indexWhere(
                          (episode) => episode.number == entry.episodeNumber,
                        );
                        if (episodeIndex < 0) return;
                      }
                      Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => PlayerScreen(
                          title: item.title,
                          streamUrl: entry.streamUrl,
                          isPrime: isPrime,
                          media: item,
                          seasons: item.seasons,
                          initialSeasonIndex: seasonIndex,
                          initialEpisodeIndex: episodeIndex,
                        ),
                      ));
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CatalogImage(
                                title: item.title,
                                url: item.poster,
                                videoUrl: item.url,
                              ),
                              const Align(
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.play_circle_fill,
                                  size: 44,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            entry.seasonNumber == null
                                ? item.title
                                : '${item.title} · ${entry.seasonNumber}. Sezon '
                                    '${entry.episodeNumber}. Bölüm',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _FeaturedHero extends StatefulWidget {
  const _FeaturedHero({
    required this.isPrime,
    required this.savedRevision,
    super.key,
  });

  final bool isPrime;
  final int savedRevision;

  @override
  State<_FeaturedHero> createState() => _FeaturedHeroState();
}

class _FeaturedHeroState extends State<_FeaturedHero> {
  final _service = TmdbService();
  late Future<DemoMedia?> _featured;
  DemoMedia? _media;
  bool? _saved;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _featured = _loadFeatured();
  }

  @override
  void didUpdateWidget(covariant _FeaturedHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.savedRevision != oldWidget.savedRevision && _media != null) {
      _loadSaved(_media!);
    }
  }

  Future<DemoMedia?> _loadFeatured() async {
    final page = await _service.fetchCategory(TmdbCategory.homeCategories[0]);
    if (page.items.isEmpty) return null;
    final media = page.items.first;
    _media = media;
    await _loadSaved(media);
    return media;
  }

  Future<void> _loadSaved(DemoMedia media) async {
    try {
      final saved = await SavedMediaService.contains(media);
      if (mounted) setState(() => _saved = saved);
    } on Exception catch (error) {
      debugPrint('Could not load saved state: $error');
    }
  }

  Future<void> _toggleSaved(DemoMedia media) async {
    if (_saved == null || _saving) return;
    final saved = !_saved!;
    setState(() => _saving = true);
    try {
      await SavedMediaService.setSaved(media, saved);
      if (mounted) setState(() => _saved = saved);
    } on Exception catch (error) {
      debugPrint('Could not save media: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Liste güncellenemedi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openDetails(DemoMedia media) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TmdbDetailScreen(media: media, isPrime: widget.isPrime),
      ),
    );
    if (mounted) await _loadSaved(media);
  }

  @override
  void dispose() {
    _service.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DemoMedia?>(
      future: _featured,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 260,
            child: Center(
              child: CircularProgressIndicator(semanticsLabel: 'Öne çıkan yükleniyor'),
            ),
          );
        }
        final media = snapshot.data;
        if (snapshot.hasError || media == null) {
          return SizedBox(
            height: 160,
            child: Center(
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _saved = null;
                  _featured = _loadFeatured();
                }),
                icon: const Icon(Icons.refresh),
                label: Text(snapshot.hasError
                    ? 'Öne çıkan yüklenemedi · Yeniden dene'
                    : 'Öne çıkan bulunamadı · Yeniden dene'),
              ),
            ),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(minHeight: 280),
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CatalogImage(
                    title: media.title,
                    url: media.imageUrl,
                    alignment: Alignment.topCenter,
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Colors.black.withValues(alpha: 0.94),
                          Colors.black.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ÖNE ÇIKAN', style: Theme.of(context).textTheme.labelLarge),
                      const SizedBox(height: 8),
                      Text(
                        media.title,
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      if (media.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 8),
                        Text(
                          media.description!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () => _openDetails(media),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('İzleme seçenekleri'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _saved == null || _saving
                                ? null
                                : () => _toggleSaved(media),
                            icon: Icon(_saved == true
                                ? Icons.bookmark
                                : Icons.bookmark_border),
                            label: Text(_saved == true
                                ? 'Listemden çıkar'
                                : 'Sonra İzle'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ComingSoonTab extends StatelessWidget {
  const _ComingSoonTab({required this.isPrime});
  final bool isPrime;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TmdbCategorySection(
          category: TmdbCategory.homeCategories[1],
          isPrime: isPrime,
        ),
      ],
    );
  }
}

class _WatchLaterTab extends StatefulWidget {
  const _WatchLaterTab({
    required this.isPrime,
    required this.homeWatchlist,
    required this.onRemoveHomeMedia,
    super.key,
  });
  final bool isPrime;
  final List<DemoMedia> homeWatchlist;
  final Future<void> Function(DemoMedia media) onRemoveHomeMedia;

  @override
  State<_WatchLaterTab> createState() => _WatchLaterTabState();
}

class _WatchLaterTabState extends State<_WatchLaterTab> {
  late Future<List<DemoMedia>> _saved;

  @override
  void initState() {
    super.initState();
    _saved = SavedMediaService.load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DemoMedia>>(
      future: _saved,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          if (snapshot.hasError) {
            return Center(child: Text('Kaydedilenler yüklenemedi: ${snapshot.error}'));
          }
          return const Center(child: CircularProgressIndicator());
        }
        final media = [...widget.homeWatchlist, ...snapshot.data!];
        if (media.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Sonra İzle listeniz boş.'),
            ),
          );
        }
        return ListView.builder(
          itemCount: media.length,
          itemBuilder: (context, index) {
            final item = media[index];
            final isHomeSaved = widget.homeWatchlist.any(
              (savedItem) =>
                  _homeMediaKey(savedItem) == _homeMediaKey(item),
            );
            return ListTile(
              leading: CatalogImage(
                title: item.title,
                url: item.imageUrl,
                width: 48,
                height: 68,
              ),
              title: Text(item.title),
              subtitle: Text(item.year?.toString() ?? item.category),
              trailing: isHomeSaved
                  ? IconButton(
                      tooltip: 'Listemden çıkar',
                      onPressed: () => widget.onRemoveHomeMedia(item),
                      icon: const Icon(Icons.bookmark),
                    )
                  : null,
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TmdbDetailScreen(
                      media: item,
                      isPrime: widget.isPrime,
                    ),
                  ),
                );
                if (mounted) setState(() => _saved = SavedMediaService.load());
              },
            );
          },
        );
      },
    );
  }
}
