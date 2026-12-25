import 'dart:convert';
import 'dart:html' as html;

import 'playlist_loader_stub.dart';

const _maxPlaylistBytes = 5 * 1024 * 1024;
const _requestTimeout = Duration(seconds: 20);

Future<String> loadPlaylist(Uri uri) async {
  try {
    final request = await html.HttpRequest.request(
      uri.toString(),
      method: 'GET',
      responseType: 'text',
    ).timeout(_requestTimeout);
    final status = request.status ?? 0;
    if (status < 200 || status >= 300) {
      throw PlaylistLoadException(
        'Oynatma listesi sunucusu HTTP $status yanıtı verdi.',
      );
    }

    final body = request.responseText ?? '';
    if (utf8.encode(body).length > _maxPlaylistBytes) {
      throw const PlaylistLoadException('Oynatma listesi 5 MB sınırını aşıyor.');
    }
    return body;
  } on PlaylistLoadException {
    rethrow;
  } on html.ProgressEvent {
    throw const PlaylistLoadException(
      'Oynatma listesi alınamadı. Bağlantıyı ve sunucunun CORS izinlerini kontrol edin.',
    );
  } on Exception {
    throw const PlaylistLoadException(
      'Oynatma listesi alınamadı. Bağlantıyı ve sunucunun CORS izinlerini kontrol edin.',
    );
  }
}
