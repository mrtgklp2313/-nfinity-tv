import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../services/share_service.dart';
import '../video/in_app_youtube_player.dart';
import '../video/youtube_video_id.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({
    super.key,
    required this.title,
    required this.streamUrl,
    required this.isPrime,
  });

  final String title;
  final String streamUrl;
  final bool isPrime;

  @override
  Widget build(BuildContext context) {
    if (!isYoutubeUrl(streamUrl)) {
      return _DirectStreamPlayerScreen(
        key: ValueKey(streamUrl),
        title: title,
        streamUrl: streamUrl,
        isPrime: isPrime,
      );
    }

    final videoId = youtubeVideoId(streamUrl);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(title, maxLines: 1)),
      body: Center(
        child: videoId == null
            ? const Text('Geçersiz veya desteklenmeyen YouTube video adresi.')
            : InAppYoutubePlayer(
                key: ValueKey(streamUrl),
                videoId: videoId,
              ),
      ),
    );
  }
}

class _DirectStreamPlayerScreen extends StatefulWidget {
  const _DirectStreamPlayerScreen({
    super.key,
    required this.title,
    required this.streamUrl,
    required this.isPrime,
  });

  final String title;
  final String streamUrl;
  final bool isPrime;

  @override
  State<_DirectStreamPlayerScreen> createState() =>
      _DirectStreamPlayerScreenState();
}

class _DirectStreamPlayerScreenState extends State<_DirectStreamPlayerScreen> {
  late final Player _player = Player();
  late final VideoController _videoController = VideoController(_player);
  late final StreamSubscription<String> _errorSubscription;

  int _quality = 720;
  double _speed = 1.0;
  bool _subtitlesEnabled = false;
  bool _audioEnabled = true;
  bool _dataSaver = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _errorSubscription = _player.stream.error.listen((message) {
      if (message.isNotEmpty && mounted) {
        setState(() => _errorMessage =
            'Bu demo yayın şu anda açılamıyor. İnternet bağlantınızı kontrol edin.');
      }
    });
    _openStream();
  }

  Future<void> _openStream() async {
    try {
      await _player.open(Media(widget.streamUrl));
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage =
            'Bu demo yayın şu anda açılamıyor. İnternet bağlantınızı kontrol edin.');
      }
    }
  }

  @override
  void dispose() {
    unawaited(_errorSubscription.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _seekBy(Duration offset) async {
    final duration = _player.state.duration;
    if (duration <= Duration.zero) return;
    final target = _player.state.position + offset;
    final bounded = target < Duration.zero
        ? Duration.zero
        : target > duration
            ? duration
            : target;
    await _player.seek(bounded);
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _speed = speed);
    await _player.setRate(speed);
  }

  Future<void> _toggleSubtitles(bool enabled) async {
    setState(() => _subtitlesEnabled = enabled);
    await _player.setSubtitleTrack(
      enabled ? SubtitleTrack.auto() : SubtitleTrack.no(),
    );
  }

  Future<void> _toggleAudio(bool enabled) async {
    setState(() => _audioEnabled = enabled);
    await _player.setAudioTrack(
      enabled ? AudioTrack.auto() : AudioTrack.no(),
    );
  }

  Future<void> _shareMedia() async {
    try {
      await ShareService.shareMedia(title: widget.title, url: widget.streamUrl);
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
                    onPressed: _shareMedia,
                    icon: const Icon(Icons.share_outlined),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Video(
                        controller: _videoController,
                        controls: null,
                        fill: Colors.black,
                      ),
                      if (_errorMessage != null)
                        Container(
                          color: Colors.black87,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.all(24),
                          child: Text(_errorMessage!,
                              textAlign: TextAlign.center),
                        )
                      else
                        StreamBuilder<bool>(
                          stream: _player.stream.buffering,
                          initialData: _player.state.buffering,
                          builder: (context, snapshot) =>
                              snapshot.data == true
                                  ? const CircularProgressIndicator()
                                  : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            FocusTraversalGroup(child: _buildControls(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: '10 saniye geri',
                onPressed: () => _seekBy(const Duration(seconds: -10)),
                icon: const Icon(Icons.replay_10),
              ),
              StreamBuilder<bool>(
                stream: _player.stream.playing,
                initialData: _player.state.playing,
                builder: (context, snapshot) {
                  final playing = snapshot.data ?? false;
                  return IconButton(
                    autofocus: true,
                    tooltip: playing ? 'Duraklat' : 'Oynat',
                    onPressed: _player.playOrPause,
                    icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  );
                },
              ),
              IconButton(
                tooltip: '10 saniye ileri',
                onPressed: () => _seekBy(const Duration(seconds: 10)),
                icon: const Icon(Icons.forward_10),
              ),
              const Spacer(),
              _qualityMenu(),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Hız'),
              DropdownButton<double>(
                value: _speed,
                items: const [
                  DropdownMenuItem(value: 0.5, child: Text('0.5x')),
                  DropdownMenuItem(value: 0.75, child: Text('0.75x')),
                  DropdownMenuItem(value: 1.0, child: Text('1.0x')),
                  DropdownMenuItem(value: 1.25, child: Text('1.25x')),
                  DropdownMenuItem(value: 1.5, child: Text('1.5x')),
                  DropdownMenuItem(value: 1.75, child: Text('1.75x')),
                  DropdownMenuItem(value: 2.0, child: Text('2.0x')),
                ],
                onChanged: (value) {
                  if (value != null) _setSpeed(value);
                },
              ),
              FilterChip(
                label: const Text('Altyazı'),
                selected: _subtitlesEnabled,
                onSelected: _toggleSubtitles,
              ),
              FilterChip(
                label: const Text('Ses'),
                selected: _audioEnabled,
                onSelected: _toggleAudio,
              ),
              FilterChip(
                label: Text(widget.isPrime
                    ? (_dataSaver ? 'Data Saver Açık' : 'Data Saver')
                    : 'Data Saver 🔒'),
                selected: _dataSaver,
                onSelected: widget.isPrime
                    ? (value) => setState(() => _dataSaver = value)
                    : (value) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Data Saver, Infinity TV Prime ile açılır.',
                            ),
                          ),
                        );
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _qualityMenu() {
    return PopupMenuButton<int>(
      tooltip: 'Çözünürlük',
      initialValue: _quality,
      onSelected: (quality) => setState(() => _quality = quality),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 480, child: Text('480p')),
        PopupMenuItem(value: 720, child: Text('720p')),
        PopupMenuItem(value: 1080, child: Text('1080p')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text('${_quality}p'),
      ),
    );
  }
}
