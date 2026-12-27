import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/services/share_service.dart';

void main() {
  const title = 'Film & Dizi';
  const url = 'https://example.com/movie/1?language=tr&x=1';

  test('builds encoded WhatsApp and Telegram share links', () {
    final whatsapp =
        ShareService.destinationUri(ShareDestination.whatsapp, title, url);
    expect(whatsapp.host, 'wa.me');
    expect(whatsapp.queryParameters['text'], '$title\n$url');

    final telegram =
        ShareService.destinationUri(ShareDestination.telegram, title, url);
    expect(telegram.host, 't.me');
    expect(telegram.queryParameters['text'], title);
    expect(telegram.queryParameters['url'], url);
  });

  test('builds an encoded SMS share link', () {
    final sms = ShareService.destinationUri(ShareDestination.sms, title, url);
    expect(sms.scheme, 'sms');
    expect(sms.queryParameters['body'], '$title\n$url');
  });
}
