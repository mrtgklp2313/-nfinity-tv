import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'youtube_video_id.dart';

class InAppYoutubePlayer extends StatefulWidget {
  const InAppYoutubePlayer({required this.videoId, super.key});

  final String videoId;

  @override
  State<InAppYoutubePlayer> createState() => _InAppYoutubePlayerState();
}

class _InAppYoutubePlayerState extends State<InAppYoutubePlayer> {
  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _subscription;
  Timer? _loadingTimer;
  String? _error;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (!isValidYoutubeVideoId(widget.videoId)) {
      setState(() => _error = 'Geçersiz YouTube video adresi.');
      return;
    }
    if (!kIsWeb &&
        !const {TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS}
            .contains(defaultTargetPlatform)) {
      setState(() => _error = 'YouTube oynatıcı bu platformda desteklenmiyor.');
      return;
    }

    YoutubePlayerController? controller;
    try {
      controller = YoutubePlayerController(
        key: widget.videoId,
        params: const YoutubePlayerParams(
          interfaceLanguage: 'tr',
          strictRelatedVideos: true,
          showFullscreenButton: false,
          showControls: false,
          enableKeyboard: false,
          pointerEvents: PointerEvents.none,
        ),
      );
      // The package's default delegate opens some YouTube links externally.
      if (!kIsWeb) {
        await controller.webViewController.setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) {
              final uri = Uri.tryParse(request.url);
              if (uri == null) return NavigationDecision.prevent;
              if (uri.toString() == 'about:blank') {
                return NavigationDecision.navigate;
              }
              final allowedHost = uri.host == 'www.youtube-nocookie.com' ||
                  uri.host == 'www.youtube.com';
              if (uri.scheme == 'https' &&
                  allowedHost &&
                  ((request.isMainFrame &&
                          (uri.path.isEmpty || uri.path == '/')) ||
                      (!request.isMainFrame &&
                          (uri.path == '/embed/' ||
                              uri.path == '/embed' ||
                              uri.path == '/embed/${widget.videoId}')))) {
                return NavigationDecision.navigate;
              }
              return NavigationDecision.prevent;
            },
            onWebResourceError: (error) {
              if (error.isForMainFrame == true && mounted) {
                setState(() => _error = 'YouTube oynatıcı yüklenemedi.');
              }
            },
          ),
        );
      }
      if (!mounted) {
        await controller.close();
        return;
      }
      _subscription = controller.stream.listen((value) {
        if (value.hasError || value.playerState != PlayerState.unknown) {
          _loadingTimer?.cancel();
        }
        if (value.hasError && mounted) {
          setState(() => _error = 'Bu YouTube videosu oynatılamıyor.');
        }
      });
      _loadingTimer = Timer(const Duration(seconds: 30), () {
        if (mounted) {
          setState(() => _error = 'YouTube oynatıcı yüklenemedi.');
        }
      });
      setState(() => _controller = controller);
      unawaited(controller.loadVideoById(videoId: widget.videoId).catchError((_) {
        if (mounted) setState(() => _error = 'YouTube oynatıcı yüklenemedi.');
      }));
    } catch (_) {
      if (controller != null) unawaited(controller.close());
      if (mounted) setState(() => _error = 'YouTube oynatıcı açılamadı.');
    }
  }

  @override
  void dispose() {
    _loadingTimer?.cancel();
    unawaited(_subscription?.cancel());
    final controller = _controller;
    if (controller != null) unawaited(controller.close());
    super.dispose();
  }

  Future<void> _seek(YoutubePlayerController controller, int seconds) async {
    try {
      final current = await controller.currentTime;
      final target = (current + seconds).clamp(0.0, double.infinity);
      await controller.seekTo(seconds: target, allowSeekAhead: true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Video konumu değiştirilemedi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text(_error!, textAlign: TextAlign.center)),
      );
    }
    final controller = _controller;
    if (controller == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        YoutubePlayer(
          controller: controller,
          enableFullScreenOnVerticalDrag: false,
          autoFullScreen: false,
        ),
        StreamBuilder<YoutubePlayerValue>(
          stream: controller.stream,
          initialData: controller.value,
          builder: (context, snapshot) {
            final playing = snapshot.data?.playerState == PlayerState.playing;
            return Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: '10 saniye geri',
                  onPressed: () => _seek(controller, -10),
                  icon: const Icon(Icons.replay_10),
                ),
                IconButton(
                  tooltip: playing ? 'Duraklat' : 'Oynat',
                  onPressed: () => playing
                      ? controller.pauseVideo()
                      : controller.playVideo(),
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                ),
                IconButton(
                  tooltip: '10 saniye ileri',
                  onPressed: () => _seek(controller, 10),
                  icon: const Icon(Icons.forward_10),
                ),
                IconButton(
                  tooltip: _muted ? 'Sesi aç' : 'Sesi kapat',
                  onPressed: () {
                    if (_muted) {
                      controller.unMute();
                    } else {
                      controller.mute();
                    }
                    setState(() => _muted = !_muted);
                  },
                  icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
                ),
                PopupMenuButton<double>(
                  tooltip: 'Oynatma hızı',
                  onSelected: controller.setPlaybackRate,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0.5, child: Text('0.5x')),
                    PopupMenuItem(value: 1.0, child: Text('1.0x')),
                    PopupMenuItem(value: 1.5, child: Text('1.5x')),
                    PopupMenuItem(value: 2.0, child: Text('2.0x')),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('${snapshot.data?.playbackRate ?? 1.0}x'),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
