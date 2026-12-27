import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

enum ShareDestination { whatsapp, telegram, sms, system }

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

  static Uri destinationUri(ShareDestination destination, String title, String url) {
    final text = '$title\n$url';
    switch (destination) {
      case ShareDestination.whatsapp:
        return Uri.https('wa.me', '/', {'text': text});
      case ShareDestination.telegram:
        return Uri.https('t.me', '/share/url', {'url': url, 'text': title});
      case ShareDestination.sms:
        return Uri.parse('sms:?body=${Uri.encodeComponent(text)}');
      case ShareDestination.system:
        throw ArgumentError('System sharing does not use a destination URI.');
    }
  }

  static Future<bool> shareMediaTo({
    required ShareDestination destination,
    required String title,
    required String url,
  }) async {
    if (destination == ShareDestination.system) {
      await shareMedia(title: title, url: url);
      return true;
    }
    return launchUrl(
      destinationUri(destination, title, url),
      mode: LaunchMode.externalApplication,
    );
  }

  static Future<void> _share({
    required String subject,
    required Uri url,
  }) async {
    await SharePlus.instance.share(ShareParams(subject: subject, uri: url));
  }
}
