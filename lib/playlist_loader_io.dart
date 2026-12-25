import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'playlist_loader_stub.dart';

const _maxPlaylistBytes = 5 * 1024 * 1024;
const _requestTimeout = Duration(seconds: 20);

Future<String> loadPlaylist(Uri uri) async {
  final client = HttpClient()..connectionTimeout = _requestTimeout;
  try {
    final request = await client.getUrl(uri).timeout(_requestTimeout);
    final response = await request.close().timeout(_requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PlaylistLoadException(
        'Oynatma listesi sunucusu HTTP ${response.statusCode} yanıtı verdi.',
      );
    }

    final bytes = BytesBuilder(copy: false);
    var length = 0;
    await for (final chunk in response) {
      length += chunk.length;
      if (length > _maxPlaylistBytes) {
        throw const PlaylistLoadException('Oynatma listesi 5 MB sınırını aşıyor.');
      }
      bytes.add(chunk);
    }
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
  } on PlaylistLoadException {
    rethrow;
  } on Exception {
    throw const PlaylistLoadException(
      'Oynatma listesi alınamadı. Bağlantıyı ve ağ erişimini kontrol edin.',
    );
  } finally {
    client.close(force: true);
  }
}
