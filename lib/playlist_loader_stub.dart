class PlaylistLoadException implements Exception {
  const PlaylistLoadException(this.message);

  final String message;

  @override
  String toString() => message;
}

Future<String> loadPlaylist(Uri uri) {
  throw const PlaylistLoadException('Bu platformda oynatma listesi yüklenemiyor.');
}
