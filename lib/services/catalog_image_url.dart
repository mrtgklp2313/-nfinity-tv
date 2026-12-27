import '../video/youtube_video_id.dart';

String? catalogImageUrl(String? source, {String? videoUrl}) {
  final videoId = videoUrl == null ? null : youtubeVideoId(videoUrl);
  if (videoId != null) return 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
  if (source == null || source.isEmpty) return null;
  final uri = Uri.tryParse(source);
  if (uri == null) return null;
  if (uri.host.toLowerCase() == 'image.tmdb.org' &&
      (uri.scheme == 'https' || uri.scheme == 'http')) {
    return 'https://wsrv.nl/?url=${Uri.encodeComponent(source)}&w=500&output=webp';
  }
  return source;
}
