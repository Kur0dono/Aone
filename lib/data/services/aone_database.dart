import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// SQLite table and database constants for Aone.
abstract final class AoneDbSchema {
  static const String dbName = 'aone.db';
  static const int dbVersion = 1;

  static const String songsTable = 'songs';
  static const String playlistsTable = 'playlists';
  static const String playlistSongsTable = 'playlist_songs';

  static const String createSongsTable = '''
    CREATE TABLE $songsTable (
      id TEXT PRIMARY KEY,
      source TEXT NOT NULL,
      youtube_id TEXT,
      path TEXT,
      content_uri TEXT,
      title TEXT NOT NULL,
      artist TEXT NOT NULL,
      duration_ms INTEGER NOT NULL,
      thumbnail TEXT,
      codec TEXT,
      bitrate INTEGER,
      size INTEGER,
      downloaded_path TEXT,
      liked INTEGER NOT NULL DEFAULT 0,
      play_count INTEGER NOT NULL DEFAULT 0,
      last_played_at INTEGER,
      added_at INTEGER
    )
  ''';

  static const String createPlaylistsTable = '''
    CREATE TABLE $playlistsTable (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )
  ''';

  static const String createPlaylistSongsTable = '''
    CREATE TABLE $playlistSongsTable (
      playlist_id TEXT NOT NULL,
      song_id TEXT NOT NULL,
      position INTEGER NOT NULL,
      PRIMARY KEY (playlist_id, song_id),
      FOREIGN KEY (playlist_id) REFERENCES $playlistsTable (id) ON DELETE CASCADE,
      FOREIGN KEY (song_id) REFERENCES $songsTable (id) ON DELETE CASCADE
    )
  ''';

  static const List<String> createIndexes = [
    'CREATE INDEX idx_songs_liked ON $songsTable (liked)',
    'CREATE INDEX idx_songs_last_played ON $songsTable (last_played_at)',
    'CREATE INDEX idx_songs_play_count ON $songsTable (play_count)',
    'CREATE INDEX idx_playlist_songs_order ON $playlistSongsTable (playlist_id, position)',
  ];
}

/// Manages opening, configuring, and closing the local SQLite database.
class AoneDatabase {
  AoneDatabase({this.customPath});

  /// Optional override path (useful for tests or isolated databases).
  final String? customPath;

  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final dbPath = customPath ?? p.join(await getDatabasesPath(), AoneDbSchema.dbName);
    _db = await openDatabase(
      dbPath,
      version: AoneDbSchema.dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute(AoneDbSchema.createSongsTable);
        await db.execute(AoneDbSchema.createPlaylistsTable);
        await db.execute(AoneDbSchema.createPlaylistSongsTable);
        for (final sql in AoneDbSchema.createIndexes) {
          await db.execute(sql);
        }
      },
    );
    return _db!;
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }
}

final aoneDatabaseProvider = Provider<AoneDatabase>((ref) {
  final db = AoneDatabase();
  ref.onDispose(() {
    db.close();
  });
  return db;
});
