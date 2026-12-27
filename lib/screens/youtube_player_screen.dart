import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../services/share_service.dart';

class YoutubePlayerScreen extends StatefulWidget {
  const YoutubePlayerScreen({
    required this.title,
    required this.videoId,
    required this.shareUrl,
    super.key,
  });

  final String title;
  final String videoId;
  final String shareUrl;

  @override
  State<YoutubePlayerScreen> createState() => _YoutubePlayerScreenState();
}

class _YoutubePlayerScreenState extends State<YoutubePlayerScreen> {
  late final YoutubePlayerController _controller =
      YoutubePlayerController.fromVideoId(
    videoId: widget.videoId,
    autoPlay: true,
    params: const YoutubePlayerParams(
      showControls: true,
      showFullscreenButton: true,
      privacyEnhancedMode: true,
      playsInline: true,
      strictRelatedVideos: true,
      interfaceLanguage: 'tr',
    ),
  );

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  Future<void> _share() async {
    try {
      await ShareService.shareMedia(title: widget.title, url: widget.shareUrl);
    } on PlatformException catch (error) {
      debugPrint('Could not share media: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paylaşım menüsü açılamadı.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Paylaş',
                    onPressed: _share,
                    icon: const Icon(Icons.share_outlined),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: YoutubePlayer(
                  controller: _controller,
                  aspectRatio: 16 / 9,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
