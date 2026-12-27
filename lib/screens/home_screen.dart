import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/demo_media.dart';
import '../services/app_update_service.dart';
import '../services/saved_media_service.dart';
import '../services/share_service.dart';
import '../services/tmdb_service.dart';
import '../widgets/comments_and_likes.dart';
import '../widgets/tmdb_category_section.dart';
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

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _loadPrime();
    _checkForUpdate();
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
    if (_isPrime || _bannerAd != null) return;
    final ad = BannerAd(
      size: AdSize.banner,
      adUnitId: 'ca-app-pub-3940256099942544/6300978111',
      listener: BannerAdListener(
        onAdLoaded: (loadedAd) {
          if (mounted && loadedAd is BannerAd) {
            setState(() => _bannerAd = loadedAd);
          } else {
            loadedAd.dispose();
          }
        },
        onAdFailedToLoad: (failedAd, _) => failedAd.dispose(),
      ),
      request: const AdRequest(),
    );
    ad.load();
  }

  @override
  void dispose() {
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
            tooltip: 'Uygulamayı Paylaş',
            onPressed: _shareApp,
            icon: const Icon(Icons.share_outlined),
          ),
          TextButton.icon(
            onPressed: _openPrime,
            icon: Icon(_isPrime ? Icons.workspace_premium : Icons.diamond_outlined),
            label: Text(_isPrime ? 'Prime' : 'Prime ol'),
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
                _DiscoverTab(isPrime: _isPrime),
                const _ComingSoonTab(),
                const _WatchLaterTab(),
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
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
                title: const Text('Gizlilik ve destek'),
                subtitle: const Text('Demo içerik uygulaması'),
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
  const _DiscoverTab({required this.isPrime});
  final bool isPrime;

  @override
  State<_DiscoverTab> createState() => _DiscoverTabState();
}

class _DiscoverTabState extends State<_DiscoverTab> {
  int _refreshToken = 0;

  Future<void> _refreshCatalog() async {
    setState(() => _refreshToken++);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refreshCatalog,
      child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Açık kaynak demolar',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Telif açısından güvenli, ücretsiz ve yasal demo içerikler. '
              'This product uses the TMDB API but is not endorsed or certified by TMDB.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
            ),
            const SizedBox(height: 16),
            for (final category in TmdbCategory.homeCategories)
              TmdbCategorySection(
                key: ValueKey('${category.id}_$_refreshToken'),
                category: category,
                isPrime: widget.isPrime,
              ),
            PublicDomainSection(
              key: ValueKey('public_domain_$_refreshToken'),
              isPrime: widget.isPrime,
            ),
            const SizedBox(height: 16),
            const CommentsAndLikes(),
          ],
      ),
    );
  }
}

class _ComingSoonTab extends StatelessWidget {
  const _ComingSoonTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        ListTile(
          leading: Icon(Icons.movie_creation_outlined),
          title: Text('Yeni açık kaynak kısa film koleksiyonu'),
          subtitle: Text('Yakında'),
        ),
        ListTile(
          leading: Icon(Icons.animation_outlined),
          title: Text('Animasyon demo seçkisi'),
          subtitle: Text('Yakında'),
        ),
      ],
    );
  }
}

class _WatchLaterTab extends StatefulWidget {
  const _WatchLaterTab();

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
                      isPrime: false,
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
