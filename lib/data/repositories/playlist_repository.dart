import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../models/playlist.dart';
import '../models/song.dart';
import '../services/aone_database.dart';

/// Persistence contract for playlists and ordered playlist songs.
abstract interface class PlaylistRepository {
  Future<Playlist> createPlaylist({
    required String title,
    String description = '',
    String? id,
    DateTime? now,
  });

  Future<List<Playlist>> getAllPlaylists();
  Future<List<PlaylistSummary>> getPlaylistSummaries();
  Future<List<PlaylistSummary>> getRecentlyPlayedPlaylists({int limit = 6});
  Future<Playlist?> getPlaylistById(String id);
  Future<void> updatePlaylist(Playlist playlist, {DateTime? now});
  Future<void> deletePlaylist(String id);

  Future<List<Song>> getSongsInPlaylist(String playlistId);
  Future<void> addSongToPlaylist(String playlistId, String songId);
  Future<void> removeSongFromPlaylist(String playlistId, String songId);
  Future<int?> removeSongForUndo(String playlistId, String songId);
  Future<void> restoreSongToPlaylist(String playlistId, String songId, int position);
  Future<void> reorderPlaylistSongs(String playlistId, List<String> orderedSongIds);
}

/// SQLite-backed [PlaylistRepository] using `sqflite`.
class SqflitePlaylistRepository implements PlaylistRepository {
  SqflitePlaylistRepository(this._aoneDatabase);

  final AoneDatabase _aoneDatabase;
  static int _idCounter = 0;

  Future<Database> get _db => _aoneDatabase.database;

  String _generateId(DateTime now) {
    _idCounter += 1;
    return 'pl_${now.microsecondsSinceEpoch}_$_idCounter';
  }

  @override
  Future<Playlist> createPlaylist({
    required String title,
    String description = '',
    String? id,
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    final playlist = Playlist(
      id: id ?? _generateId(timestamp),
      title: title.trim(),
      description: description.trim(),
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    final db = await _db;
    await db.insert(
      AoneDbSchema.playlistsTable,
      playlist.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return playlist;
  }

  @override
  Future<List<Playlist>> getAllPlaylists() async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.playlistsTable,
      orderBy: 'updated_at DESC, title COLLATE NOCASE ASC',
    );
    return rows.map(Playlist.fromMap).toList();
  }

  @override
  Future<List<PlaylistSummary>> getPlaylistSummaries() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT p.*,
             COUNT(ps.song_id) AS song_count,
             (SELECT s.thumbnail
              FROM ${AoneDbSchema.playlistSongsTable} ps2
              INNER JOIN ${AoneDbSchema.songsTable} s ON s.id = ps2.song_id
              WHERE ps2.playlist_id = p.id
              ORDER BY ps2.position ASC
              LIMIT 1) AS first_art
      FROM ${AoneDbSchema.playlistsTable} p
      LEFT JOIN ${AoneDbSchema.playlistSongsTable} ps ON ps.playlist_id = p.id
      GROUP BY p.id
      ORDER BY p.updated_at DESC, p.title COLLATE NOCASE ASC
    ''');
    return rows.map(PlaylistSummary.fromMap).toList();
  }

  @override
  Future<List<PlaylistSummary>> getRecentlyPlayedPlaylists({int limit = 6}) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT p.*,
             COUNT(ps.song_id) AS song_count,
             (SELECT s2.thumbnail
              FROM ${AoneDbSchema.playlistSongsTable} ps2
              INNER JOIN ${AoneDbSchema.songsTable} s2 ON s2.id = ps2.song_id
              WHERE ps2.playlist_id = p.id
              ORDER BY ps2.position ASC
              LIMIT 1) AS first_art
      FROM ${AoneDbSchema.playlistsTable} p
      INNER JOIN ${AoneDbSchema.playlistSongsTable} ps ON ps.playlist_id = p.id
      INNER JOIN ${AoneDbSchema.songsTable} s ON s.id = ps.song_id
      GROUP BY p.id
      HAVING MAX(s.last_played_at) IS NOT NULL
      ORDER BY MAX(s.last_played_at) DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(PlaylistSummary.fromMap).toList();
  }

  @override
  Future<Playlist?> getPlaylistById(String id) async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.playlistsTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Playlist.fromMap(rows.first);
  }

  @override
  Future<void> updatePlaylist(Playlist playlist, {DateTime? now}) async {
    final updated = playlist.copyWith(
      title: playlist.title.trim(),
      description: playlist.description.trim(),
      updatedAt: now ?? DateTime.now(),
    );
    final db = await _db;
    await db.update(
      AoneDbSchema.playlistsTable,
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [updated.id],
    );
  }

  @override
  Future<void> deletePlaylist(String id) async {
    final db = await _db;
    await db.delete(
      AoneDbSchema.playlistsTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<List<Song>> getSongsInPlaylist(String playlistId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT s.*
      FROM ${AoneDbSchema.songsTable} s
      INNER JOIN ${AoneDbSchema.playlistSongsTable} ps
        ON ps.song_id = s.id
      WHERE ps.playlist_id = ?
      ORDER BY ps.position ASC
      ''',
      [playlistId],
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<void> addSongToPlaylist(String playlistId, String songId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final existing = await txn.query(
        AoneDbSchema.playlistSongsTable,
        columns: ['song_id'],
        where: 'playlist_id = ? AND song_id = ?',
        whereArgs: [playlistId, songId],
        limit: 1,
      );
      if (existing.isNotEmpty) return;

      final result = await txn.rawQuery(
        '''
        SELECT COALESCE(MAX(position), -1) + 1 AS next_pos
        FROM ${AoneDbSchema.playlistSongsTable}
        WHERE playlist_id = ?
        ''',
        [playlistId],
      );
      final nextPos = (result.first['next_pos'] as int?) ?? 0;

      await txn.insert(
        AoneDbSchema.playlistSongsTable,
        PlaylistSong(
          playlistId: playlistId,
          songId: songId,
          position: nextPos,
        ).toMap(),
      );

      await txn.update(
        AoneDbSchema.playlistsTable,
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [playlistId],
      );
    });
  }

  @override
  Future<void> removeSongFromPlaylist(String playlistId, String songId) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(
        AoneDbSchema.playlistSongsTable,
        where: 'playlist_id = ? AND song_id = ?',
        whereArgs: [playlistId, songId],
      );

      // Re-normalize positions so ordering remains contiguous (0..n-1).
      final remaining = await txn.query(
        AoneDbSchema.playlistSongsTable,
        columns: ['song_id'],
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
        orderBy: 'position ASC',
      );
      for (var i = 0; i < remaining.length; i++) {
        await txn.update(
          AoneDbSchema.playlistSongsTable,
          {'position': i},
          where: 'playlist_id = ? AND song_id = ?',
          whereArgs: [playlistId, remaining[i]['song_id']],
        );
      }

      await txn.update(
        AoneDbSchema.playlistsTable,
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [playlistId],
      );
    });
  }

  @override
  Future<int?> removeSongForUndo(String playlistId, String songId) async {
    final db = await _db;
    return db.transaction((txn) async {
      final rows = await txn.query(
        AoneDbSchema.playlistSongsTable,
        columns: ['position'],
        where: 'playlist_id = ? AND song_id = ?',
        whereArgs: [playlistId, songId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final position = rows.first['position'] as int;
      await txn.delete(
        AoneDbSchema.playlistSongsTable,
        where: 'playlist_id = ? AND song_id = ?',
        whereArgs: [playlistId, songId],
      );
      return position;
    });
  }

  @override
  Future<void> restoreSongToPlaylist(String playlistId, String songId, int position) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.rawUpdate(
        '''
        UPDATE ${AoneDbSchema.playlistSongsTable}
        SET position = position + 1
        WHERE playlist_id = ? AND position >= ?
        ''',
        [playlistId, position],
      );
      await txn.insert(
        AoneDbSchema.playlistSongsTable,
        PlaylistSong(playlistId: playlistId, songId: songId, position: position).toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      await txn.update(
        AoneDbSchema.playlistsTable,
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [playlistId],
      );
    });
  }

  @override
  Future<void> reorderPlaylistSongs(String playlistId, List<String> orderedSongIds) async {
    final db = await _db;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (var i = 0; i < orderedSongIds.length; i++) {
        batch.update(
          AoneDbSchema.playlistSongsTable,
          {'position': i},
          where: 'playlist_id = ? AND song_id = ?',
          whereArgs: [playlistId, orderedSongIds[i]],
        );
      }
      batch.update(
        AoneDbSchema.playlistsTable,
        {'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [playlistId],
      );
      await batch.commit(noResult: true);
    });
  }
}

final playlistRepositoryProvider = Provider<PlaylistRepository>((ref) {
  return SqflitePlaylistRepository(ref.watch(aoneDatabaseProvider));
});

/// Reactive list of all user playlists.
class PlaylistsNotifier extends AsyncNotifier<List<Playlist>> {
  @override
  Future<List<Playlist>> build() => ref.watch(playlistRepositoryProvider).getAllPlaylists();

  Future<Playlist> create({required String title, String description = ''}) async {
    final playlist = await ref.read(playlistRepositoryProvider).createPlaylist(
          title: title,
          description: description,
        );
    ref.invalidateSelf();
    return playlist;
  }

  Future<void> rename(Playlist playlist, {required String title, String? description}) async {
    await ref.read(playlistRepositoryProvider).updatePlaylist(
          playlist.copyWith(title: title, description: description ?? playlist.description),
        );
    ref.invalidateSelf();
  }

  Future<void> delete(String playlistId) async {
    await ref.read(playlistRepositoryProvider).deletePlaylist(playlistId);
    ref.invalidateSelf();
    ref.invalidate(playlistSongsProvider(playlistId));
  }

  Future<void> addSong(String playlistId, String songId) async {
    await ref.read(playlistRepositoryProvider).addSongToPlaylist(playlistId, songId);
    ref.invalidateSelf();
    ref.invalidate(playlistSongsProvider(playlistId));
  }

  Future<void> removeSong(String playlistId, String songId) async {
    await ref.read(playlistRepositoryProvider).removeSongFromPlaylist(playlistId, songId);
    ref.invalidateSelf();
    ref.invalidate(playlistSongsProvider(playlistId));
  }

  Future<void> reorder(String playlistId, List<String> orderedSongIds) async {
    await ref.read(playlistRepositoryProvider).reorderPlaylistSongs(playlistId, orderedSongIds);
    ref.invalidateSelf();
    ref.invalidate(playlistSongsProvider(playlistId));
  }
}

final playlistsProvider = AsyncNotifierProvider<PlaylistsNotifier, List<Playlist>>(PlaylistsNotifier.new);

/// Ordered list of songs belonging to a given playlist id.
final playlistSongsProvider = FutureProvider.family<List<Song>, String>((ref, playlistId) {
  return ref.watch(playlistRepositoryProvider).getSongsInPlaylist(playlistId);
});
