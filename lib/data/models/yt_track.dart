/// A YouTube search result.
class YtTrack {
  const YtTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.duration,
    required this.thumbnail,
  });

  /// The 11-character YouTube video id.
  final String id;
  final String title;
  final String artist;
  final Duration duration;
  final String thumbnail;

  factory YtTrack.fromJson(Map<String, dynamic> j) => YtTrack(
        id: j['id'] as String,
        title: j['title'] as String,
        artist: j['artist'] as String,
        duration: Duration(seconds: j['duration'] as int),
        thumbnail: j['thumbnail'] as String,
      );
}

/// A song ready to play: [url] is a direct audio link that expires after about 6 hours.
class YtStream {
  const YtStream({
    required this.track,
    required this.url,
    required this.ext,
    required this.codec,
    required this.bitrateKbps,
    required this.sizeBytes,
    required this.headers,
  });

  final YtTrack track;
  final String url;

  /// File type, usually m4a.
  final String ext;

  /// AAC or OPUS (null if unknown).
  final String? codec;
  final int bitrateKbps;
  final int? sizeBytes;

  /// Send these HTTP headers when playing [url], or YouTube may refuse it.
  final Map<String, String> headers;

  factory YtStream.fromJson(Map<String, dynamic> j) => YtStream(
        track: YtTrack.fromJson(j),
        url: j['url'] as String,
        ext: j['ext'] as String,
        codec: j['acodec'] as String?,
        bitrateKbps: j['abr'] as int,
        sizeBytes: (j['filesize'] as num?)?.toInt(),
        headers: Map<String, String>.from(j['headers'] as Map),
      );
}
