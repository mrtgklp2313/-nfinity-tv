import 'playlist_loader_stub.dart'
    if (dart.library.io) 'playlist_loader_io.dart'
    if (dart.library.html) 'playlist_loader_web.dart' as platform;

export 'playlist_loader_stub.dart' show PlaylistLoadException;

Future<String> loadPlaylist(Uri uri) => platform.loadPlaylist(uri);
