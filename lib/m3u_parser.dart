class PlaylistEntry {
  const PlaylistEntry({
    required this.title,
    required this.streamUrl,
    required this.groupTitle,
    this.logoUrl,
  });

  final String title;
  final String streamUrl;
  final String groupTitle;
  final String? logoUrl;
}

class M3uParser {
  static List<PlaylistEntry> parse(String source) {
    final lines = source
        .replaceFirst('\uFEFF', '')
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    if (lines.isEmpty || !lines.first.startsWith('#EXTM3U')) {
      throw const FormatException('Dosya geçerli bir M3U oynatma listesi değil.');
    }

    final entries = <PlaylistEntry>[];
    Map<String, String>? attributes;
    String? title;

    for (final line in lines.skip(1)) {
      if (line.startsWith('#EXTINF:')) {
        final separator = _findSeparator(line);
        if (separator < 0) {
          attributes = const {};
          title = null;
          continue;
        }

        final metadata = line.substring(0, separator);
        attributes = {
          for (final match in RegExp(r'([\w-]+)\s*=\s*"([^"]*)"')
              .allMatches(metadata))
            match.group(1)!.toLowerCase(): match.group(2)!.trim(),
        };
        title = line.substring(separator + 1).trim();
      } else if (!line.startsWith('#') && attributes != null) {
        final parsedTitle = title?.isNotEmpty == true
            ? title!
            : attributes['tvg-name'] ?? '';
        if (parsedTitle.isNotEmpty) {
          entries.add(
            PlaylistEntry(
              title: parsedTitle,
              streamUrl: line,
              groupTitle: attributes['group-title'] ?? '',
              logoUrl: _nonEmpty(attributes['tvg-logo']),
            ),
          );
        }
        attributes = null;
        title = null;
      }
    }

    if (entries.isEmpty) {
      throw const FormatException('Oynatma listesinde içerik bulunamadı.');
    }
    return List.unmodifiable(entries);
  }

  static int _findSeparator(String line) {
    var insideQuotes = false;
    for (var index = 0; index < line.length; index++) {
      final character = line[index];
      if (character == '"') insideQuotes = !insideQuotes;
      if (character == ',' && !insideQuotes) return index;
    }
    return -1;
  }

  static String? _nonEmpty(String? value) {
    if (value == null || value.isEmpty) return null;
    return value;
  }
}

enum MediaSection { live, movies, series }

MediaSection sectionFor(PlaylistEntry entry) {
  final group = entry.groupTitle.toLowerCase();
  if (RegExp(r'film|movie|cinema|vod').hasMatch(group)) {
    return MediaSection.movies;
  }
  if (RegExp(r'dizi|series|serial|episode|show').hasMatch(group)) {
    return MediaSection.series;
  }
  return MediaSection.live;
}
