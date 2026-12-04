class VideoBlockContent {
  final String title;
  final String url;
  final String videoId;
  final String caption;

  const VideoBlockContent({
    this.title = '',
    required this.url,
    required this.videoId,
    this.caption = '',
  });

  static String? extractYoutubeId(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;

    final host = uri.host.replaceFirst(RegExp(r'^www\.'), '').toLowerCase();
    String? candidate;

    if (host == 'youtu.be') {
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segments.isNotEmpty) {
        candidate = segments.first;
      }
    } else if (host == 'youtube.com' ||
        host == 'm.youtube.com' ||
        host == 'youtube-nocookie.com') {
      if (uri.path == '/watch') {
        candidate = uri.queryParameters['v'];
      } else if (uri.pathSegments.length >= 2 &&
          (uri.pathSegments.first == 'embed' ||
              uri.pathSegments.first == 'shorts')) {
        candidate = uri.pathSegments[1];
      }
    }

    if (candidate != null && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(candidate)) {
      return candidate;
    }
    return null;
  }

  factory VideoBlockContent.fromJson(Map<String, dynamic> json) {
    final url = json['url']?.toString() ?? '';
    final rawId = json['videoId']?.toString() ?? '';
    final resolvedId =
        rawId.isNotEmpty ? rawId : (extractYoutubeId(url) ?? '');

    return VideoBlockContent(
      title: json['title']?.toString() ?? '',
      url: url,
      videoId: resolvedId,
      caption: json['caption']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'url': url,
      'videoId': videoId,
      'caption': caption,
    };
  }
}
