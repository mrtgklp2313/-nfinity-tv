import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'player_screen.dart';
import 'prime_screen.dart';

class DemoMedia {
  const DemoMedia({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String url;
  final IconData icon;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const demoStreams = [
    DemoMedia(
      title: 'Big Buck Bunny',
      subtitle: 'Açık kaynak demo • 480p/720p/1080p',
      url:
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
      icon: Icons.park_outlined,
    ),
    DemoMedia(
      title: 'Tears of Steel',
      subtitle: 'Açık kaynak demo • Bilimkurgu',
      url:
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
      icon: Icons.science_outlined,
    ),
  ];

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
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Keşfet'),
            Tab(text: 'Yakında Çıkacaklar'),
            Tab(text: 'Sonra İzle'),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _DiscoverTab(isPrime: _isPrime),
                _ComingSoonTab(),
                _WatchLaterTab(),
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

class _DiscoverTab extends StatelessWidget {
  const _DiscoverTab({required this.isPrime});
  final bool isPrime;

  @override
  Widget build(BuildContext context) {
    return ListView(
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
        for (final item in HomeScreen.demoStreams)
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PlayerScreen(
                    title: item.title,
                    streamUrl: item.url,
                    isPrime: isPrime,
                  ),
                ),
              ),
              child: SizedBox(
                height: 176,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        color: const Color(0xFF25283A),
                        child: Icon(item.icon, size: 64, color: Colors.white54),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.title,
                              style: Theme.of(context).textTheme.titleMedium),
                          Text(item.subtitle,
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        const CommentsAndLikes(),
      ],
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
