import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../models/demo_media.dart';
import '../services/playback_history_service.dart';
import '../services/share_service.dart';
import '../video/in_app_youtube_player.dart';
import '../video/youtube_video_id.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.title,
    required this.streamUrl,
    required this.isPrime,
    this.seasons = const [],
    this.initialSeasonIndex = 0,
    this.initialEpisodeIndex = 0,
    this.media,
  });

  final String title;
  final String streamUrl;
  final bool isPrime;
  final List<DemoSeason> seasons;
  final int initialSeasonIndex;
  final int initialEpisodeIndex;
  final DemoMedia? media;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late int _seasonIndex = widget.initialSeasonIndex;
  late int _episodeIndex = widget.initialEpisodeIndex;

  DemoEpisode? get _episode {
    if (_seasonIndex < 0 || _seasonIndex >= widget.seasons.length) return null;
    final episodes = widget.seasons[_seasonIndex].episodes;
    if (_episodeIndex < 0 || _episodeIndex >= episodes.length) return null;
    return episodes[_episodeIndex];
  }

  Widget? _episodeMenu() {
    if (_episode == null) return null;
    return PopupMenuButton<(int, int)>(
      tooltip: 'Bölüm seç',
      onSelected: (selection) => setState(() {
        _seasonIndex = selection.$1;
        _episodeIndex = selection.$2;
      }),
      itemBuilder: (_) => [
        for (var season = 0; season < widget.seasons.length; season++)
          for (var episode = 0;
              episode < widget.seasons[season].episodes.length;
              episode++)
            PopupMenuItem(
              value: (season, episode),
              enabled: widget.seasons[season].episodes[episode].streamUrl.isNotEmpty,
              child: Text(
                '${widget.seasons[season].number}. Sezon · '
                '${widget.seasons[season].episodes[episode].number}. '
                '${widget.seasons[season].episodes[episode].title}',
              ),
            ),
      ],
      icon: const Icon(Icons.playlist_play),
    );
  }

  @override
  Widget build(BuildContext context) {
    final episode = _episode;
    final streamUrl = episode?.streamUrl ?? widget.streamUrl;
    final title = episode == null
        ? widget.title
        : '${widget.title} · ${episode.number}. ${episode.title}';
    final media = widget.media ??
        DemoMedia(
          title: widget.title,
          subtitle: '',
          url: widget.streamUrl,
          category: widget.seasons.isEmpty ? 'Film' : 'Dizi',
          icon: Icons.movie,
          type: widget.seasons.isEmpty ? 'movie' : 'series',
          seasons: widget.seasons,
        );
    final history = PlaybackHistoryEntry(
      media: media,
      streamUrl: streamUrl,
      position: Duration.zero,
      duration: Duration.zero,
      seasonNumber: episode == null ? null : widget.seasons[_seasonIndex].number,
      episodeNumber: episode?.number,
    );
    if (!isYoutubeUrl(streamUrl)) {
      return _DirectStreamPlayerScreen(
        key: ValueKey((history.key, streamUrl)),
        title: title,
        streamUrl: streamUrl,
        isPrime: widget.isPrime,
        episodeMenu: _episodeMenu(),
        history: history,
      );
    }

    final videoId = youtubeVideoId(streamUrl);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(title, maxLines: 1),
        actions: [if (_episodeMenu() case final menu?) menu],
      ),
      body: Center(
        child: videoId == null
            ? const Text('Geçersiz veya desteklenmeyen YouTube video adresi.')
            : InAppYoutubePlayer(
                key: ValueKey((history.key, streamUrl)),
                videoId: videoId,
                history: history,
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
    required this.history,
    this.episodeMenu,
  });

  final String title;
  final String streamUrl;
  final bool isPrime;
  final PlaybackHistoryEntry history;
  final Widget? episodeMenu;

  @override
  State<_DirectStreamPlayerScreen> createState() =>
      _DirectStreamPlayerScreenState();
}

class _DirectStreamPlayerScreenState extends State<_DirectStreamPlayerScreen>
    with WidgetsBindingObserver {
  late final Player _player = Player();
  late final VideoController _videoController = VideoController(_player);
  late final StreamSubscription<String> _errorSubscription;

  int _quality = 720;
  double _speed = 1.0;
  bool _subtitlesEnabled = false;
  bool _audioEnabled = true;
  bool _dataSaver = false;
  String? _errorMessage;
  Future<void> _openQueue = Future.value();
  int _openGeneration = 0;
  Timer? _progressTimer;
  bool _ready = false;
  bool _completed = false;
  StreamSubscription<bool>? _completedSubscription;
  StreamSubscription<bool>? _playingSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _errorSubscription = _player.stream.error.listen((message) {
      if (message.isNotEmpty && mounted) {
        setState(() => _errorMessage =
            'Bu demo yayın şu anda açılamıyor. İnternet bağlantınızı kontrol edin.');
      }
    });
    _completedSubscription = _player.stream.completed.listen((completed) {
      if (completed && _ready) {
        _completed = true;
        _saveProgress(completed: true);
      }
    });
    _playingSubscription = _player.stream.playing.listen((playing) {
      if (playing) {
        _completed = false;
      } else {
        _saveProgress();
      }
    });
    _progressTimer = Timer.periodic(const Duration(seconds: 5), (_) => _saveProgress());
    _queueStream(widget.streamUrl);
  }

  @override
  void didUpdateWidget(covariant _DirectStreamPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.streamUrl != oldWidget.streamUrl) {
      _saveProgress();
      _ready = false;
      _completed = false;
      _errorMessage = null;
      _queueStream(widget.streamUrl);
    }
  }

  void _queueStream(String url) {
    final generation = ++_openGeneration;
    _openQueue = _openQueue.then((_) async {
      if (!mounted || generation != _openGeneration) return;
      try {
        final position = await PlaybackHistoryService.positionFor(widget.history);
        if (!mounted || generation != _openGeneration) return;
        await _player.open(Media(url), play: false);
        if (!mounted || generation != _openGeneration) return;
        final duration = _player.state.duration;
        if (duration > Duration.zero && position >= duration) {
          unawaited(PlaybackHistoryService.save(widget.history, completed: true));
        } else if (position > Duration.zero) {
          await _player.seek(position);
        }
        if (!mounted || generation != _openGeneration) return;
        _ready = true;
        await _player.play();
      } catch (_) {
        if (mounted && generation == _openGeneration) {
          setState(() => _errorMessage =
              'Bu demo yayın şu anda açılamıyor. İnternet bağlantınızı kontrol edin.');
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progressTimer?.cancel();
    _saveProgress();
    _openGeneration++;
    unawaited(_errorSubscription.cancel());
    unawaited(_completedSubscription?.cancel());
    unawaited(_playingSubscription?.cancel());
    unawaited(_openQueue.whenComplete(() => _player.dispose()));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveProgress();
  }

  void _saveProgress({bool completed = false}) {
    if (!_ready || (_completed && !completed)) return;
    final history = widget.history;
    unawaited(PlaybackHistoryService.save(PlaybackHistoryEntry(
      media: history.media,
      streamUrl: history.streamUrl,
      seasonNumber: history.seasonNumber,
      episodeNumber: history.episodeNumber,
      position: _player.state.position,
      duration: _player.state.duration,
    ), completed: completed));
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
                  if (widget.episodeMenu != null) widget.episodeMenu!,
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
