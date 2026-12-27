String? youtubeVideoIdFromUrl(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
    return null;
  }

  final host = uri.host.toLowerCase();
  String? videoId;
  if (host == 'youtu.be') {
    videoId = uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
  } else if (const {
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
    'youtube-nocookie.com',
    'www.youtube-nocookie.com',
  }.contains(host)) {
    final segments = uri.pathSegments;
    if (uri.path == '/watch') {
      videoId = uri.queryParameters['v'];
    } else if (segments.length >= 2 &&
        const {'embed', 'live', 'shorts'}.contains(segments.first)) {
      videoId = segments[1];
    }
  }

  return videoId != null &&
          RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId)
      ? videoId
      : null;
}
