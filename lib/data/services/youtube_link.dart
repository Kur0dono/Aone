/// What the text typed or pasted into Search is (Kotlin app: yt/YouTubeLink.kt).
sealed class LinkKind {
  const LinkKind();
}

/// A link to one YouTube video: look it up and show the Link Result card.
final class VideoLink extends LinkKind {
  const VideoLink(this.id);
  final String id;
}

/// A YouTube playlist link (no single video in it). Not supported yet.
final class PlaylistLink extends LinkKind {
  const PlaylistLink();
}

/// A link we can't play: another website, or a YouTube page that isn't a video.
final class OtherLink extends LinkKind {
  const OtherLink();
}

/// Not a link: plain words, so search by name.
final class NotALink extends LinkKind {
  const NotALink();
}

const _hosts = {'youtube.com', 'www.youtube.com', 'm.youtube.com', 'music.youtube.com', 'youtu.be'};
final _videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');
final _looksLikeUrl = RegExp(r'^(https?://|www\.)|^[\w-]+(\.[\w-]+)+/', caseSensitive: false);

/// Reads youtube.com/watch?v=…, youtu.be/…, music.youtube.com, /shorts/, /live/ and /embed/ links.
LinkKind parseLink(String text) {
  final raw = text.trim();
  if (raw.isEmpty || raw.contains(' ')) return const NotALink();
  final uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
  final host = uri?.host.toLowerCase() ?? '';
  if (!_hosts.contains(host)) return _looksLikeUrl.hasMatch(raw) ? const OtherLink() : const NotALink();

  final path = uri!.pathSegments;
  final query = uri.queryParameters;
  final id = switch (path.firstOrNull) {
    _ when host == 'youtu.be' => path.firstOrNull,
    'watch' => query['v'],
    'shorts' || 'live' || 'embed' => path.elementAtOrNull(1),
    _ => null,
  };
  if (id != null && _videoId.hasMatch(id)) return VideoLink(id);
  if (query.containsKey('list')) return const PlaylistLink();
  return const OtherLink();
}
