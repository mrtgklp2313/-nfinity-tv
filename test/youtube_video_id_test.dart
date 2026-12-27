import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/video/youtube_video_id.dart';

void main() {
  test('extracts IDs from supported HTTPS YouTube URLs', () {
    for (final url in [
      'https://www.youtube.com/watch?v=KaEBUv2bu6k&t=1',
      'https://youtu.be/KaEBUv2bu6k',
      'https://www.youtube-nocookie.com/embed/KaEBUv2bu6k',
      'https://youtube.com/shorts/KaEBUv2bu6k',
    ]) {
      expect(youtubeVideoId(url), 'KaEBUv2bu6k');
      expect(isYoutubeUrl(url), isTrue);
    }
  });

  test('rejects invalid IDs, unsupported paths, and lookalike domains', () {
    expect(youtubeVideoId('https://youtube.com/watch?v=invalid'), isNull);
    expect(youtubeVideoId('http://youtube.com/watch?v=KaEBUv2bu6k'), isNull);
    expect(youtubeVideoId('https://youtube.com/channel/KaEBUv2bu6k'), isNull);
    expect(youtubeVideoId('https://youtube.com.example.org/watch?v=KaEBUv2bu6k'),
        isNull);
    expect(isYoutubeUrl('https://youtube.com.example.org/watch?v=KaEBUv2bu6k'),
        isFalse);
    expect(isYoutubeUrl('https://archive.org/video.mp4'), isFalse);
  });
}
