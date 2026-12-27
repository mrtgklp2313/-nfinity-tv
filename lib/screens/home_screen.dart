import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/demo_media.dart';
import '../services/admin_service.dart';
import '../services/app_update_service.dart';
import '../services/saved_media_service.dart';
import '../services/share_service.dart';
import '../services/tmdb_service.dart';
import '../widgets/comments_and_likes.dart';
import '../widgets/tmdb_category_section.dart';
import 'device_link_screen.dart';
import 'admin_screen.dart';
import 'player_screen.dart';
import 'prime_screen.dart';
import 'tmdb_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _isPrime = false;
  BannerAd? _bannerAd;
  bool _bannerLoading = false;
  int _savedRevision = 0;
  List<AdminMedia> _adminMedia = [];
  String _announcement = '';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(_onTabChanged);
    _loadPrime();
    _loadAdmin();
    _checkForUpdate();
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
        title: const Text(
          'INFINITY TV',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.8),
        ),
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
                  announcement: _announcement,
                ),
                _ComingSoonTab(isPrime: _isPrime),
                _WatchLaterTab(key: ValueKey(_savedRevision), isPrime: _isPrime),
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
                leading: const Icon(Icons.live_tv),
                title: const Text('Infinity TV'),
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
    required this.announcement,
  });
  final bool isPrime;
  final int savedRevision;
  final List<AdminMedia> adminMedia;
  final String announcement;

  @override
  State<_DiscoverTab> createState() => _DiscoverTabState();
}

class _DiscoverTabState extends State<_DiscoverTab> {
  int _refreshToken = 0;
  int _selectedCategory = 0;

  static const _filters = [
    'Tümü',
    'Türk Dizileri',
    'Yerli Filmler',
    'Yabancı Filmler',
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

  List<TmdbCategory> get _categories => switch (_selectedCategory) {
        1 => [TmdbCategory.homeCategories[3]],
        2 => [_localMovies],
        3 => [_foreignMovies],
        4 => [TmdbCategory.homeCategories[1]],
        _ => TmdbCategory.homeCategories,
      };

  Future<void> _refreshCatalog() async {
    TmdbService.invalidateCache();
    setState(() => _refreshToken++);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    final featured = widget.adminMedia.where((item) => item.featured).toList();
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
              _AdminMediaTile(media: featured.last, isPrime: widget.isPrime, featured: true)
            else
              _FeaturedHero(
                key: ValueKey('hero_$_refreshToken'),
                isPrime: widget.isPrime,
                savedRevision: widget.savedRevision,
              ),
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
            if (_selectedCategory == 0)
              for (final category in widget.adminMedia.map((item) => item.category).toSet()) ...[
                Text(category, style: Theme.of(context).textTheme.titleLarge),
                for (final item in widget.adminMedia.where((item) => item.category == category))
                  _AdminMediaTile(media: item, isPrime: widget.isPrime),
                const SizedBox(height: 16),
              ],
            Text(
              'This product uses the TMDB API but is not endorsed or certified by TMDB.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
            ),
            const SizedBox(height: 16),
            for (final category in _categories)
              TmdbCategorySection(
                key: ValueKey('${category.id}_$_refreshToken'),
                category: category,
                isPrime: widget.isPrime,
              ),
            if (_selectedCategory == 0) ...[
              PublicDomainSection(
                key: ValueKey('public_domain_$_refreshToken'),
                isPrime: widget.isPrime,
              ),
              const SizedBox(height: 16),
              const CommentsAndLikes(),
            ],
          ],
      ),
    );
  }
}

class _AdminMediaTile extends StatelessWidget {
  const _AdminMediaTile({
    required this.media,
    required this.isPrime,
    this.featured = false,
  });

  final AdminMedia media;
  final bool isPrime;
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
              if (media.poster.isNotEmpty)
                Positioned.fill(
                  child: Image.network(
                    media.poster,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              Positioned.fill(child: Container(color: Colors.black.withValues(alpha: 0.7))),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ÖNE ÇIKAN'),
                    const SizedBox(height: 8),
                    Text(media.title, style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    Text(media.description, maxLines: 3, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _play(context),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('İzle'),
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
        leading: media.poster.isEmpty
            ? Icon(media.isSeries ? Icons.tv : Icons.movie)
            : Image.network(
                media.poster,
                width: 48,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.movie),
              ),
        title: Text(media.title),
        subtitle: Text(
          '${media.category} · ${media.isSeries ? 'Dizi' : 'Film'}'
          '${media.description.isEmpty ? '' : '\n${media.description}'}',
        ),
        isThreeLine: media.description.isNotEmpty,
        trailing: const Icon(Icons.play_circle_outline),
        onTap: () => _play(context),
      ),
    );
  }

  void _play(BuildContext context) {
    Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PlayerScreen(
              title: media.title,
              streamUrl: media.url,
              isPrime: isPrime,
            ),
          ),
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
                if (media.imageUrl != null)
                  Positioned.fill(
                    child: Image.network(
                      media.imageUrl!,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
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
  const _WatchLaterTab({required this.isPrime, super.key});
  final bool isPrime;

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
        final media = snapshot.data!;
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
            return ListTile(
              leading: item.imageUrl == null
                  ? Icon(item.icon)
                  : Image.network(
                      item.imageUrl!,
                      width: 48,
                      height: 68,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(item.icon),
                    ),
              title: Text(item.title),
              subtitle: Text(item.year?.toString() ?? item.category),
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
