import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.downloadUrl,
    required this.releaseNotes,
  });

  final String version;
  final Uri downloadUrl;
  final String releaseNotes;
}

class AppUpdateService {
  static final Uri _versionUri = Uri.parse(
    'https://raw.githubusercontent.com/mrtgklp2313/-nfinity-tv/ana/remote/version.json',
  );
  static const _requestTimeout = Duration(seconds: 10);

  static Future<AppUpdate?> checkForUpdate() async {
    final currentVersion = (await PackageInfo.fromPlatform()).version;
    final response = await http.get(
      _versionUri,
      headers: const {'Cache-Control': 'no-cache'},
    ).timeout(_requestTimeout);
    if (response.statusCode != 200) {
      throw FormatException(
        'Sürüm sunucusu HTTP ${response.statusCode} yanıtı verdi.',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['version'] is! String ||
        decoded['downloadUrl'] is! String) {
      throw const FormatException('Sürüm dosyasının biçimi geçersiz.');
    }

    final remoteVersion = decoded['version'] as String;
    final downloadUrl = Uri.tryParse(decoded['downloadUrl'] as String);
    if (downloadUrl == null ||
        downloadUrl.scheme != 'https' ||
        downloadUrl.host.isEmpty) {
      throw const FormatException('Sürüm indirme adresi geçersiz.');
    }
    final releaseNotes = decoded['releaseNotes'];
    if (releaseNotes != null && releaseNotes is! String) {
      throw const FormatException('Sürüm notlarının biçimi geçersiz.');
    }

    if (!_isNewer(remoteVersion, currentVersion)) return null;
    return AppUpdate(
      version: remoteVersion,
      downloadUrl: downloadUrl,
      releaseNotes: releaseNotes as String? ?? '',
    );
  }

  static bool _isNewer(String remote, String current) {
    final remoteParts = _versionParts(remote);
    final currentParts = _versionParts(current);
    for (var index = 0; index < 3; index++) {
      if (remoteParts[index] != currentParts[index]) {
        return remoteParts[index] > currentParts[index];
      }
    }
    return remoteParts[3] == 0 && currentParts[3] != 0;
  }

  static List<int> _versionParts(String version) {
    final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)(?:-([^+]+))?(?:\+.*)?$')
        .firstMatch(version);
    if (match == null) {
      throw FormatException('Uygulama sürümü geçersiz: $version');
    }
    return [
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
      match[4] == null ? 0 : 1,
    ];
  }
}
