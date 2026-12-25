import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/demo_media.dart';
import '../services/app_update_service.dart';
import '../services/remote_catalog_service.dart';
import '../services/share_service.dart';
import 'player_screen.dart';
import 'prime_screen.dart';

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
  late Future<List<DemoMedia>> _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = RemoteCatalogService.loadCatalog();
  }

  Future<void> _refreshCatalog() async {
    final nextCatalog = RemoteCatalogService.loadCatalog();
    setState(() => _catalog = nextCatalog);
    try {
      await nextCatalog;
    } on Exception catch (error) {
      debugPrint('Could not refresh media catalog: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DemoMedia>>(
      future: _catalog,
      builder: (context, snapshot) => RefreshIndicator(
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
              'Telif açısından güvenli, ücretsiz ve yasal demo içerikler.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
            ),
            const SizedBox(height: 16),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (snapshot.hasError)
              Column(
                children: [
                  const Text('Katalog yüklenemedi. Yenilemek için dokunun.'),
                  TextButton.icon(
                    onPressed: _refreshCatalog,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Yeniden dene'),
                  ),
                ],
              )
            else
              for (final item in snapshot.data ?? const <DemoMedia>[])
                _MediaCatalogCard(
                  item: item,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlayerScreen(
                        title: item.title,
                        streamUrl: item.url,
                        isPrime: widget.isPrime,
                      ),
                    ),
                  ),
                ),
            const SizedBox(height: 16),
            const CommentsAndLikes(),
          ],
        ),
      ),
    );
  }
}

class _MediaCatalogCard extends StatefulWidget {
  const _MediaCatalogCard({required this.item, required this.onTap});

  final DemoMedia item;
  final VoidCallback onTap;

  @override
  State<_MediaCatalogCard> createState() => _MediaCatalogCardState();
}

class _MediaCatalogCardState extends State<_MediaCatalogCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: _focused
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: widget.onTap,
        onFocusChange: (focused) => setState(() => _focused = focused),
        focusColor:
            Theme.of(context).colorScheme.primary.withValues(alpha: 0.18),
        child: SizedBox(
          height: 176,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFF25283A),
                  child: Icon(
                    widget.item.icon,
                    size: 64,
                    color: Colors.white54,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.item.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${widget.item.category}'
                      '${widget.item.year == null ? '' : ' · ${widget.item.year}'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (widget.item.description != null)
                      Text(
                        widget.item.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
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

class _WatchLaterTab extends StatelessWidget {
  const _WatchLaterTab();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Sonra İzle listesi boş.\nBir demo içeriği açmak için Keşfet sekmesini kullanın.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class CommentsAndLikes extends StatefulWidget {
  const CommentsAndLikes({super.key});

  @override
  State<CommentsAndLikes> createState() => _CommentsAndLikesState();
}

class _CommentsAndLikesState extends State<CommentsAndLikes> {
  bool _liked = false;
  bool _isSpoiler = true;
  final _commentController = TextEditingController();
  final _comments = <String>[];

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Yorumlar & Beğeniler',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                IconButton(
                  tooltip: _liked ? 'Beğeniyi kaldır' : 'Beğen',
                  onPressed: () => setState(() => _liked = !_liked),
                  icon: Icon(_liked ? Icons.favorite : Icons.favorite_border,
                      color: _liked ? Colors.redAccent : null),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Spoiler bulanıklaştır'),
              value: _isSpoiler,
              onChanged: (value) => setState(() => _isSpoiler = value),
            ),
            ImageFiltered(
              imageFilter: _isSpoiler
                  ? ImageFilter.blur(sigmaX: 8, sigmaY: 8)
                  : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _isSpoiler
                      ? 'Spoiler içeren örnek yorum (bulanık modu)'
                      : 'Spoiler içeren örnek yorum: Son sahne herkesi şaşırtıyor!',
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentController,
              decoration: const InputDecoration(
                labelText: 'Yorum ekle',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () {
                  final comment = _commentController.text.trim();
                  if (comment.isEmpty) return;
                  setState(() {
                    _comments.add(comment);
                    _commentController.clear();
                  });
                },
                child: const Text('Gönder'),
              ),
            ),
            for (final comment in _comments) ListTile(title: Text(comment)),
          ],
        ),
      ),
    );
  }
}
