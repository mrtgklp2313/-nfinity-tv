import 'package:flutter_test/flutter_test.dart';
import 'package:infinity_tv/m3u_parser.dart';

void main() {
  group('M3uParser', () {
    test('reads names, groups, logos, and stream URLs', () {
      const source = '''
#EXTM3U
#EXTINF:-1 tvg-name="News HD" tvg-logo="https://example.test/logo.png" group-title="News",News HD
https://example.test/live.m3u8
''';

      final entries = M3uParser.parse(source);

      expect(entries, hasLength(1));
      expect(entries.single.title, 'News HD');
      expect(entries.single.groupTitle, 'News');
      expect(entries.single.logoUrl, 'https://example.test/logo.png');
      expect(entries.single.streamUrl, 'https://example.test/live.m3u8');
      expect(sectionFor(entries.single), MediaSection.live);
    });

    test('classifies movie and series group names', () {
      const source = '''
#EXTM3U
#EXTINF:-1 group-title="Movies",A Film
https://example.test/movie.mp4
#EXTINF:-1 group-title="Series",A Show
https://example.test/episode.mkv
''';

      final entries = M3uParser.parse(source);

      expect(sectionFor(entries[0]), MediaSection.movies);
      expect(sectionFor(entries[1]), MediaSection.series);
    });

    test('rejects content without an M3U header or entries', () {
      expect(() => M3uParser.parse('not a playlist'), throwsFormatException);
      expect(() => M3uParser.parse('#EXTM3U'), throwsFormatException);
    });
  });
}
