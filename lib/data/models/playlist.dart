/// A user-created playlist stored in the local database.
///
/// Liked Songs is not stored as a playlist; it is queried from `songs.liked = 1`.
class Playlist {
  const Playlist({
    required this.id,
    required this.title,
    this.description = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final DateTime createdAt;
  final DateTime updatedAt;

  Playlist copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Playlist(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Serializes to a SQLite row map.
  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  /// Deserializes from a SQLite row map.
  factory Playlist.fromMap(Map<String, Object?> map) => Playlist(
        id: map['id'] as String,
        title: map['title'] as String,
        description: (map['description'] as String?) ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Playlist &&
          id == other.id &&
          title == other.title &&
          description == other.description &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(id, title, description, createdAt, updatedAt);

  @override
  String toString() => 'Playlist(id: $id, title: $title)';
}

/// Join table entry linking a [Playlist] and a [Song] at a specific order [position].
class PlaylistSong {
  const PlaylistSong({
    required this.playlistId,
    required this.songId,
    required this.position,
  });

  final String playlistId;
  final String songId;
  final int position;

  PlaylistSong copyWith({
    String? playlistId,
    String? songId,
    int? position,
  }) {
    return PlaylistSong(
      playlistId: playlistId ?? this.playlistId,
      songId: songId ?? this.songId,
      position: position ?? this.position,
    );
  }

  /// Serializes to a SQLite row map.
  Map<String, Object?> toMap() => {
        'playlist_id': playlistId,
        'song_id': songId,
        'position': position,
      };

  /// Deserializes from a SQLite row map.
  factory PlaylistSong.fromMap(Map<String, Object?> map) => PlaylistSong(
        playlistId: map['playlist_id'] as String,
        songId: map['song_id'] as String,
        position: map['position'] as int,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaylistSong &&
          playlistId == other.playlistId &&
          songId == other.songId &&
          position == other.position;

  @override
  int get hashCode => Object.hash(playlistId, songId, position);

  @override
  String toString() => 'PlaylistSong(playlistId: $playlistId, songId: $songId, position: $position)';
}

/// Summary row for displaying a playlist card with song count and cover art.
class PlaylistSummary {
  const PlaylistSummary({
    required this.playlist,
    required this.songCount,
    this.firstArt,
  });

  final Playlist playlist;
  final int songCount;
  final String? firstArt;

  factory PlaylistSummary.fromMap(Map<String, Object?> map) => PlaylistSummary(
        playlist: Playlist.fromMap(map),
        songCount: (map['song_count'] as int?) ?? 0,
        firstArt: map['first_art'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaylistSummary &&
          playlist == other.playlist &&
          songCount == other.songCount &&
          firstArt == other.firstArt;

  @override
  int get hashCode => Object.hash(playlist, songCount, firstArt);

  @override
  String toString() => 'PlaylistSummary(playlist: ${playlist.title}, songCount: $songCount)';
}
