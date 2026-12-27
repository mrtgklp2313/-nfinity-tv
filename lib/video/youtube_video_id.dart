final _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

bool isYoutubeUrl(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null) return false;
  final host = uri.host.toLowerCase();
  return host == 'youtube.com' ||
      host.endsWith('.youtube.com') ||
      host == 'youtube-nocookie.com' ||
      host.endsWith('.youtube-nocookie.com') ||
      host == 'youtu.be' ||
      host.endsWith('.youtu.be');
}

String? youtubeVideoId(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'https') return null;
  final host = uri.host.toLowerCase();
  final segments = uri.pathSegments;
  String? id;
  if (host == 'youtu.be' || host == 'www.youtu.be') {
    if (segments.length == 1) id = segments.first;
  } else if (const {
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'youtube-nocookie.com',
    'www.youtube-nocookie.com',
  }.contains(host)) {
    if (uri.path == '/watch') {
      id = uri.queryParameters['v'];
    } else if (segments.length == 2 &&
        const {'embed', 'shorts', 'live'}.contains(segments.first)) {
      id = segments.last;
    }
  }
  return id != null && _videoIdPattern.hasMatch(id) ? id : null;
}

bool isValidYoutubeVideoId(String value) => _videoIdPattern.hasMatch(value);
