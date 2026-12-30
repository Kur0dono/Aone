import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../models/song.dart';
import '../services/aone_database.dart';

/// Persistence contract for songs.
abstract interface class SongRepository {
  Future<void> upsertSong(Song song);
  Future<void> upsertSongs(List<Song> songs);
  Future<void> syncLocalSongs(List<Song> scanned, {bool Function(String path)? isGone});
  Future<Song?> getSongById(String id);
  Future<List<Song>> getAllSongs();
  Future<List<Song>> getSongsBySource(SongSource source);
  Future<List<Song>> getLocalSongs({PhoneSort sort = PhoneSort.recent});
  Future<List<Song>> searchLibrary(String query, {int limit = 50});
  Future<List<Song>> getDownloadedSongs();
  Future<List<Song>> getLikedSongs();
  Future<List<Song>> getRecentSongs({int limit = 20});
  Future<List<Song>> getMostPlayedSongs({int limit = 20});
  Future<void> setLiked(String songId, {required bool liked});
  Future<void> recordPlay(String songId, {DateTime? playedAt});
  Future<void> updateDownloadedPath(String songId, String? path);
  Future<void> deleteSong(String id);
}

/// SQLite-backed [SongRepository] using `sqflite`.
class SqfliteSongRepository implements SongRepository {
  SqfliteSongRepository(this._aoneDatabase);

  final AoneDatabase _aoneDatabase;

  Future<Database> get _db => _aoneDatabase.database;

  Future<void> _upsertInTxn(Transaction txn, Song song) async {
    final updateFields = song.toMap()
      ..remove('id')
      ..remove('liked')
      ..remove('play_count')
      ..remove('last_played_at')
      ..remove('added_at')
      ..remove('downloaded_path');

    final updated = await txn.update(
      AoneDbSchema.songsTable,
      updateFields,
      where: 'id = ?',
      whereArgs: [song.id],
    );
    if (updated == 0) {
      await txn.insert(
        AoneDbSchema.songsTable,
        song.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  @override
  Future<void> upsertSong(Song song) async {
    final db = await _db;
    await db.transaction((txn) => _upsertInTxn(txn, song));
  }

  @override
  Future<void> upsertSongs(List<Song> songs) async {
    if (songs.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      for (final song in songs) {
        await _upsertInTxn(txn, song);
      }
    });
  }

  @override
  Future<void> syncLocalSongs(List<Song> scanned, {bool Function(String path)? isGone}) async {
    final db = await _db;
    final checkGone = isGone ?? (_) => false;
    await db.transaction((txn) async {
      final existing = await txn.query(
        AoneDbSchema.songsTable,
        columns: ['id', 'path'],
        where: 'source = ?',
        whereArgs: [SongSource.local.value],
      );

      // Match by file path so a new MediaStore id never creates a duplicate or drops likes/playlists.
      final existingIdByPath = <String, String>{};
      final existingPathById = <String, String?>{};
      final takenIds = <String>{};
      for (final row in existing) {
        final id = row['id'] as String;
        final path = row['path'] as String?;
        takenIds.add(id);
        existingPathById[id] = path;
        if (path != null) {
          existingIdByPath[path] = id;
        }
      }

      final keepPaths = scanned.map((s) => s.path).whereType<String>().toSet();
      final savedIds = <String>{};

      for (final song in scanned) {
        final oldId = song.path == null ? null : existingIdByPath[song.path!];
        if (oldId != null) {
          savedIds.add(oldId);
          await _upsertInTxn(txn, song.copyWith(id: oldId));
          continue;
        }

        // Guard against Android reusing a MediaStore id for a different file.
        var candidateId = song.id;
        if (takenIds.contains(candidateId)) {
          final ownerPath = existingPathById[candidateId];
          final ownerStillKept = ownerPath == null || keepPaths.contains(ownerPath) || !checkGone(ownerPath);
          if (ownerStillKept) {
            final suffixBase = song.path?.hashCode.toUnsigned(32) ?? 1;
            var attempt = 0;
            do {
              candidateId = attempt == 0 ? '${song.id}_$suffixBase' : '${song.id}_${suffixBase}_$attempt';
              attempt++;
            } while (takenIds.contains(candidateId));
          }
        }

        takenIds.add(candidateId);
        savedIds.add(candidateId);
        existingPathById[candidateId] = song.path;
        if (song.path != null) existingIdByPath[song.path!] = candidateId;
        await _upsertInTxn(txn, song.copyWith(id: candidateId));
      }

      final toDelete = <String>[];
      for (final row in existing) {
        final id = row['id'] as String;
        final path = row['path'] as String?;
        if (savedIds.contains(id) || path == null || keepPaths.contains(path)) continue;
        if (checkGone(path)) {
          toDelete.add(id);
        }
      }

      // Chunk deletes so older SQLite builds stay under the 999 bound-parameter limit.
      for (var i = 0; i < toDelete.length; i += 500) {
        final chunk = toDelete.sublist(i, i + 500 > toDelete.length ? toDelete.length : i + 500);
        final placeholders = List.filled(chunk.length, '?').join(',');
        await txn.delete(
          AoneDbSchema.songsTable,
          where: 'id IN ($placeholders)',
          whereArgs: chunk,
        );
      }
    });
  }

  @override
  Future<Song?> getSongById(String id) async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.songsTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Song.fromMap(rows.first);
  }

  @override
  Future<List<Song>> getAllSongs() async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.songsTable,
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<List<Song>> getSongsBySource(SongSource source) async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.songsTable,
      where: 'source = ?',
      whereArgs: [source.value],
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<List<Song>> getLocalSongs({PhoneSort sort = PhoneSort.recent}) async {
    final db = await _db;
    final orderBy = switch (sort) {
      PhoneSort.recent => 'added_at DESC, title COLLATE NOCASE ASC',
      PhoneSort.title => 'title COLLATE NOCASE ASC',
      PhoneSort.artist => 'artist COLLATE NOCASE ASC, title COLLATE NOCASE ASC',
      PhoneSort.size => 'size DESC, title COLLATE NOCASE ASC',
    };
    final rows = await db.query(
      AoneDbSchema.songsTable,
      where: 'source = ?',
      whereArgs: [SongSource.local.value],
      orderBy: orderBy,
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<List<Song>> searchLibrary(String query, {int limit = 50}) async {
    final db = await _db;
    final q = '%${query.trim()}%';
    final rows = await db.query(
      AoneDbSchema.songsTable,
      where: 'title LIKE ? OR artist LIKE ?',
      whereArgs: [q, q],
      orderBy: 'title COLLATE NOCASE ASC',
      limit: limit,
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<List<Song>> getDownloadedSongs() async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.songsTable,
      where: 'downloaded_path IS NOT NULL AND downloaded_path != ?',
      whereArgs: [''],
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<List<Song>> getLikedSongs() async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.songsTable,
      where: 'liked = 1',
      orderBy: 'title COLLATE NOCASE ASC',
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<List<Song>> getRecentSongs({int limit = 20}) async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.songsTable,
      where: 'last_played_at IS NOT NULL',
      orderBy: 'last_played_at DESC',
      limit: limit,
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<List<Song>> getMostPlayedSongs({int limit = 20}) async {
    final db = await _db;
    final rows = await db.query(
      AoneDbSchema.songsTable,
      where: 'play_count > 0',
      orderBy: 'play_count DESC, last_played_at DESC',
      limit: limit,
    );
    return rows.map(Song.fromMap).toList();
  }

  @override
  Future<void> setLiked(String songId, {required bool liked}) async {
    final db = await _db;
    await db.update(
      AoneDbSchema.songsTable,
      {'liked': liked ? 1 : 0},
      where: 'id = ?',
      whereArgs: [songId],
    );
  }

  @override
  Future<void> recordPlay(String songId, {DateTime? playedAt}) async {
    final db = await _db;
    final timestamp = (playedAt ?? DateTime.now()).millisecondsSinceEpoch;
    await db.rawUpdate(
      '''
      UPDATE ${AoneDbSchema.songsTable}
      SET play_count = play_count + 1,
          last_played_at = ?
      WHERE id = ?
      ''',
      [timestamp, songId],
    );
  }

  @override
  Future<void> updateDownloadedPath(String songId, String? path) async {
    final db = await _db;
    await db.update(
      AoneDbSchema.songsTable,
      {'downloaded_path': path},
      where: 'id = ?',
      whereArgs: [songId],
    );
  }

  @override
  Future<void> deleteSong(String id) async {
    final db = await _db;
    await db.delete(
      AoneDbSchema.songsTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

final songRepositoryProvider = Provider<SongRepository>((ref) {
  return SqfliteSongRepository(ref.watch(aoneDatabaseProvider));
});

/// Reactive list of all songs in the database.
class SongsNotifier extends AsyncNotifier<List<Song>> {
  @override
  Future<List<Song>> build() => ref.watch(songRepositoryProvider).getAllSongs();

  Future<void> upsert(Song song) async {
    await ref.read(songRepositoryProvider).upsertSong(song);
    ref.invalidateSelf();
    ref.invalidate(likedSongsProvider);
  }

  Future<void> toggleLiked(String songId, {required bool liked}) async {
    await ref.read(songRepositoryProvider).setLiked(songId, liked: liked);
    ref.invalidateSelf();
    ref.invalidate(likedSongsProvider);
  }

  Future<void> recordPlay(String songId, {DateTime? playedAt}) async {
    await ref.read(songRepositoryProvider).recordPlay(songId, playedAt: playedAt);
    ref.invalidateSelf();
  }

  Future<void> delete(String songId) async {
    await ref.read(songRepositoryProvider).deleteSong(songId);
    ref.invalidateSelf();
    ref.invalidate(likedSongsProvider);
  }
}

final songsProvider = AsyncNotifierProvider<SongsNotifier, List<Song>>(SongsNotifier.new);

/// All songs marked as liked (`liked == true`).
final likedSongsProvider = FutureProvider<List<Song>>((ref) {
  return ref.watch(songRepositoryProvider).getLikedSongs();
});
