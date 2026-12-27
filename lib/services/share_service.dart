import 'package:share_plus/share_plus.dart';

class ShareService {
  static Future<void> shareApp() => _share(
        subject: 'Infinity TV',
        url: Uri.parse('https://github.com/mrtgklp2313/-nfinity-tv'),
      );

  static Future<void> shareMedia({
    required String title,
    required String url,
  }) =>
      _share(subject: title, url: Uri.parse(url));

  static Future<void> _share({
    required String subject,
    required Uri url,
  }) async {
    await SharePlus.instance.share(ShareParams(subject: subject, uri: url));
  }
}
