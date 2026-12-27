import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../services/playback_history_service.dart';
import 'youtube_video_id.dart';

class InAppYoutubePlayer extends StatefulWidget {
  const InAppYoutubePlayer({required this.videoId, this.history, super.key});

  final String videoId;
  final PlaybackHistoryEntry? history;

  @override
  State<InAppYoutubePlayer> createState() => _InAppYoutubePlayerState();
}

class _InAppYoutubePlayerState extends State<InAppYoutubePlayer>
    with WidgetsBindingObserver {
  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _subscription;
  Timer? _loadingTimer;
  String? _error;
  bool _muted = false;
  Timer? _progressTimer;
  Future<void> _captureQueue = Future.value();
  bool _ready = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
      final history = widget.history;
      final position = history == null
          ? Duration.zero
          : await PlaybackHistoryService.positionFor(history);
      if (!mounted) return;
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
        if (value.playerState == PlayerState.playing) {
          _ready = true;
          _completed = false;
        } else if (value.playerState == PlayerState.ended && _ready) {
          _completed = true;
          _captureProgress(controller!, completed: true);
        } else if (value.playerState == PlayerState.paused && _ready) {
          _captureProgress(controller!);
        }
      });
      _progressTimer = Timer.periodic(const Duration(seconds: 5), (_) {
        _captureProgress(controller!);
      });
      _loadingTimer = Timer(const Duration(seconds: 30), () {
        if (mounted) {
          setState(() => _error = 'YouTube oynatıcı yüklenemedi.');
        }
      });
      setState(() => _controller = controller);
      unawaited(controller.loadVideoById(
        videoId: widget.videoId,
        startSeconds: position.inMilliseconds / 1000,
      ).catchError((_) {
        if (mounted) setState(() => _error = 'YouTube oynatıcı yüklenemedi.');
      }));
    } catch (_) {
      if (controller != null) unawaited(controller.close());
      if (mounted) setState(() => _error = 'YouTube oynatıcı açılamadı.');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _loadingTimer?.cancel();
    _progressTimer?.cancel();
    unawaited(_subscription?.cancel());
    final controller = _controller;
    if (controller != null) {
      _captureProgress(controller);
      unawaited(_captureQueue.whenComplete(() => controller.close()));
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (state != AppLifecycleState.resumed && controller != null) {
      _captureProgress(controller);
    }
  }

  void _captureProgress(YoutubePlayerController controller, {bool completed = false}) {
    final history = widget.history;
    if (history == null || !_ready || (_completed && !completed)) return;
    _captureQueue = PlaybackHistoryService.capture(() async {
      try {
        final position = completed
            ? 0.0
            : await controller.currentTime.timeout(const Duration(seconds: 2));
        final duration = completed
            ? 0.0
            : await controller.duration.timeout(const Duration(seconds: 2));
        if (!position.isFinite || !duration.isFinite) return null;
        return PlaybackHistoryEntry(
          media: history.media,
          streamUrl: history.streamUrl,
          seasonNumber: history.seasonNumber,
          episodeNumber: history.episodeNumber,
          position: Duration(milliseconds: (position * 1000).round()),
          duration: Duration(milliseconds: (duration * 1000).round()),
        );
      } catch (_) {
        return null;
      }
    }, completed: completed);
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
