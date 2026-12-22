import 'yt_track.dart';

/// Where a [Song] comes from.
enum SongSource {
  local('local'),
  youtube('youtube');

  const SongSource(this.value);
  final String value;

  static SongSource fromValue(String raw) => switch (raw) {
        'local' => SongSource.local,
        'youtube' => SongSource.youtube,
        _ => throw ArgumentError('Unknown SongSource: $raw'),
      };
}

/// Sort options for songs on the phone.
enum PhoneSort {
  recent('Recently Added'),
  title('Title'),
  artist('Artist'),
  size('Size');

  const PhoneSort(this.label);
  final String label;
}

/// A song stored in the local database (from the phone or YouTube).
class Song {
  const Song({
    required this.id,
    required this.source,
    this.youtubeId,
    this.path,
    this.contentUri,
    required this.title,
    required this.artist,
    required this.duration,
    this.thumbnail,
    this.codec,
    this.bitrate,
    this.size,
    this.downloadedPath,
    this.liked = false,
    this.playCount = 0,
    this.lastPlayedAt,
    this.addedAt,
  });

  final String id;
  final SongSource source;

  /// 11-character YouTube video id, when [source] is [SongSource.youtube].
  final String? youtubeId;

  /// Local file path, when [source] is [SongSource.local].
  final String? path;

  /// Android MediaStore content URI for local phone songs.
  final String? contentUri;

  final String title;
  final String artist;
  final Duration duration;

  /// Remote thumbnail URL (YouTube) or local artwork URI.
  final String? thumbnail;

  /// Audio codec (e.g. AAC, OPUS, MP3, FLAC).
  final String? codec;

  /// Bitrate in kbps.
  final int? bitrate;

  /// File size in bytes.
  final int? size;

  /// Local path of a downloaded YouTube song, if saved for offline play.
  final String? downloadedPath;

  final bool liked;
  final int playCount;
  final DateTime? lastPlayedAt;
  final DateTime? addedAt;

  /// Converts a YouTube search result ([YtTrack]) into a [Song].
  factory Song.fromYtTrack(YtTrack track) => Song(
        id: 'yt_${track.id}',
        source: SongSource.youtube,
        youtubeId: track.id,
        title: track.title,
        artist: track.artist,
        duration: track.duration,
        thumbnail: track.thumbnail,
      );

  /// True when the song can be played directly from local storage.
  bool get isAvailableOffline =>
      source == SongSource.local ? (path != null && path!.isNotEmpty) : (downloadedPath != null && downloadedPath!.isNotEmpty);

  static const Object _unset = Object();

  Song copyWith({
    String? id,
    SongSource? source,
    Object? youtubeId = _unset,
    Object? path = _unset,
    Object? contentUri = _unset,
    String? title,
    String? artist,
    Duration? duration,
    Object? thumbnail = _unset,
    Object? codec = _unset,
    Object? bitrate = _unset,
    Object? size = _unset,
    Object? downloadedPath = _unset,
    bool? liked,
    int? playCount,
    Object? lastPlayedAt = _unset,
    Object? addedAt = _unset,
  }) {
    return Song(
      id: id ?? this.id,
      source: source ?? this.source,
      youtubeId: youtubeId == _unset ? this.youtubeId : youtubeId as String?,
      path: path == _unset ? this.path : path as String?,
      contentUri: contentUri == _unset ? this.contentUri : contentUri as String?,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      duration: duration ?? this.duration,
      thumbnail: thumbnail == _unset ? this.thumbnail : thumbnail as String?,
      codec: codec == _unset ? this.codec : codec as String?,
      bitrate: bitrate == _unset ? this.bitrate : bitrate as int?,
      size: size == _unset ? this.size : size as int?,
      downloadedPath: downloadedPath == _unset ? this.downloadedPath : downloadedPath as String?,
      liked: liked ?? this.liked,
      playCount: playCount ?? this.playCount,
      lastPlayedAt: lastPlayedAt == _unset ? this.lastPlayedAt : lastPlayedAt as DateTime?,
      addedAt: addedAt == _unset ? this.addedAt : addedAt as DateTime?,
    );
  }

  /// Serializes to a SQLite row map.
  Map<String, Object?> toMap() => {
        'id': id,
        'source': source.value,
        'youtube_id': youtubeId,
        'path': path,
        'content_uri': contentUri,
        'title': title,
        'artist': artist,
        'duration_ms': duration.inMilliseconds,
        'thumbnail': thumbnail,
        'codec': codec,
        'bitrate': bitrate,
        'size': size,
        'downloaded_path': downloadedPath,
        'liked': liked ? 1 : 0,
        'play_count': playCount,
        'last_played_at': lastPlayedAt?.millisecondsSinceEpoch,
        'added_at': addedAt?.millisecondsSinceEpoch,
      };

  /// Deserializes from a SQLite row map.
  factory Song.fromMap(Map<String, Object?> map) => Song(
        id: map['id'] as String,
        source: SongSource.fromValue(map['source'] as String),
        youtubeId: map['youtube_id'] as String?,
        path: map['path'] as String?,
        contentUri: map['content_uri'] as String?,
        title: map['title'] as String,
        artist: map['artist'] as String,
        duration: Duration(milliseconds: map['duration_ms'] as int),
        thumbnail: map['thumbnail'] as String?,
        codec: map['codec'] as String?,
        bitrate: map['bitrate'] as int?,
        size: map['size'] as int?,
        downloadedPath: map['downloaded_path'] as String?,
        liked: (map['liked'] as int) == 1,
        playCount: map['play_count'] as int,
        lastPlayedAt: map['last_played_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(map['last_played_at'] as int),
        addedAt: map['added_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(map['added_at'] as int),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Song &&
          id == other.id &&
          source == other.source &&
          youtubeId == other.youtubeId &&
          path == other.path &&
          contentUri == other.contentUri &&
          title == other.title &&
          artist == other.artist &&
          duration == other.duration &&
          thumbnail == other.thumbnail &&
          codec == other.codec &&
          bitrate == other.bitrate &&
          size == other.size &&
          downloadedPath == other.downloadedPath &&
          liked == other.liked &&
          playCount == other.playCount &&
          lastPlayedAt == other.lastPlayedAt &&
          addedAt == other.addedAt;

  @override
  int get hashCode => Object.hash(
        id,
        source,
        youtubeId,
        path,
        contentUri,
        title,
        artist,
        duration,
        thumbnail,
        codec,
        bitrate,
        size,
        downloadedPath,
        liked,
        playCount,
        lastPlayedAt,
        addedAt,
      );

  @override
  String toString() => 'Song(id: $id, title: $title, artist: $artist, source: ${source.value})';
}
