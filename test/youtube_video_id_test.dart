import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/screens/youtube_video_id.dart';

void main() {
  group('youtubeVideoIdFromUrl', () {
    test('extracts IDs from official YouTube URL formats', () {
      expect(
        youtubeVideoIdFromUrl('https://www.youtube.com/watch?v=abc_123-XyZ'),
        'abc_123-XyZ',
      );
      expect(
        youtubeVideoIdFromUrl('https://youtu.be/abc_123-XyZ?t=12'),
        'abc_123-XyZ',
      );
      expect(
        youtubeVideoIdFromUrl(
          'https://www.youtube-nocookie.com/embed/abc_123-XyZ',
        ),
        'abc_123-XyZ',
      );
      expect(
        youtubeVideoIdFromUrl('https://youtube.com/live/abc_123-XyZ'),
        'abc_123-XyZ',
      );
    });

    test('rejects invalid IDs, unsupported hosts, and non-HTTP URLs', () {
      expect(youtubeVideoIdFromUrl('https://youtube.com/watch?v=short'), isNull);
      expect(
        youtubeVideoIdFromUrl(
          'https://youtube.com.evil.example/watch?v=abc_123-XyZ',
        ),
        isNull,
      );
      expect(
        youtubeVideoIdFromUrl('file:///youtube.com/watch?v=abc_123-XyZ'),
        isNull,
      );
    });
  });
}
