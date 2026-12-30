import 'package:aone/data/models/playlist.dart';
import 'package:aone/data/models/song.dart';
import 'package:aone/data/models/yt_track.dart';
import 'package:aone/data/repositories/playlist_repository.dart';
import 'package:aone/data/repositories/song_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemorySongRepository implements SongRepository {
  final Map<String, Song> _songs = {};

  @override
  Future<void> upsertSong(Song song) async {
    _songs[song.id] = song;
  }

  @override
  Future<void> upsertSongs(List<Song> songs) async {
    for (final song in songs) {
      _songs[song.id] = song;
    }
  }

  @override
  Future<void> syncLocalSongs(List<Song> scanned, {bool Function(String path)? isGone}) async {
    final checkGone = isGone ?? (_) => false;
    final idByPath = <String, String>{};
    final pathById = <String, String?>{};
    final takenIds = <String>{};
    for (final s in _songs.values) {
      if (s.source != SongSource.local) continue;
      takenIds.add(s.id);
      pathById[s.id] = s.path;
      if (s.path != null) idByPath[s.path!] = s.id;
    }
    final keep = scanned.map((s) => s.path).whereType<String>().toSet();
    final savedIds = <String>{};
    for (final song in scanned) {
      final oldId = song.path == null ? null : idByPath[song.path!];
      if (oldId != null) {
        savedIds.add(oldId);
        final old = _songs[oldId]!;
        _songs[oldId] = song.copyWith(
          id: oldId,
          liked: old.liked,
          playCount: old.playCount,
          lastPlayedAt: old.lastPlayedAt,
          addedAt: old.addedAt,
          downloadedPath: old.downloadedPath,
        );
        continue;
      }
      var candidateId = song.id;
      if (takenIds.contains(candidateId)) {
        final ownerPath = pathById[candidateId];
        final ownerStillKept = ownerPath == null || keep.contains(ownerPath) || !checkGone(ownerPath);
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
      pathById[candidateId] = song.path;
      if (song.path != null) idByPath[song.path!] = candidateId;
      _songs[candidateId] = song.copyWith(id: candidateId);
    }
    final removeIds = _songs.values
        .where((s) => s.source == SongSource.local && !savedIds.contains(s.id) && s.path != null && !keep.contains(s.path) && checkGone(s.path!))
        .map((s) => s.id)
        .toList();
    for (final id in removeIds) {
      _songs.remove(id);
    }
  }

  @override
  Future<Song?> getSongById(String id) async => _songs[id];

  @override
  Future<List<Song>> getAllSongs() async {
    final list = _songs.values.toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return list;
  }

  @override
  Future<List<Song>> getSongsBySource(SongSource source) async {
    final all = await getAllSongs();
    return all.where((s) => s.source == source).toList();
  }

  @override
  Future<List<Song>> getLocalSongs({PhoneSort sort = PhoneSort.recent}) async {
    final list = _songs.values.where((s) => s.source == SongSource.local).toList();
    list.sort((a, b) => switch (sort) {
          PhoneSort.recent => (b.addedAt?.millisecondsSinceEpoch ?? 0).compareTo(a.addedAt?.millisecondsSinceEpoch ?? 0),
          PhoneSort.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          PhoneSort.artist => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
          PhoneSort.size => (b.size ?? 0).compareTo(a.size ?? 0),
        });
    return list;
  }

  @override
  Future<List<Song>> searchLibrary(String query, {int limit = 50}) async {
    final q = query.trim().toLowerCase();
    final all = await getAllSongs();
    return all
        .where((s) => s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q))
        .take(limit)
        .toList();
  }

  @override
  Future<List<Song>> getDownloadedSongs() async {
    final all = await getAllSongs();
    return all.where((s) => s.downloadedPath != null && s.downloadedPath!.isNotEmpty).toList();
  }

  @override
  Future<List<Song>> getLikedSongs() async {
    final all = await getAllSongs();
    return all.where((s) => s.liked).toList();
  }

  @override
  Future<List<Song>> getRecentSongs({int limit = 20}) async {
    final list = _songs.values.where((s) => s.lastPlayedAt != null).toList()
      ..sort((a, b) => b.lastPlayedAt!.compareTo(a.lastPlayedAt!));
    return list.take(limit).toList();
  }

  @override
  Future<List<Song>> getMostPlayedSongs({int limit = 20}) async {
    final list = _songs.values.where((s) => s.playCount > 0).toList()
      ..sort((a, b) {
        final byCount = b.playCount.compareTo(a.playCount);
        if (byCount != 0) return byCount;
        final aTime = a.lastPlayedAt?.millisecondsSinceEpoch ?? 0;
        final bTime = b.lastPlayedAt?.millisecondsSinceEpoch ?? 0;
        return bTime.compareTo(aTime);
      });
    return list.take(limit).toList();
  }

  @override
  Future<void> setLiked(String songId, {required bool liked}) async {
    final song = _songs[songId];
    if (song == null) return;
    _songs[songId] = song.copyWith(liked: liked);
  }

  @override
  Future<void> recordPlay(String songId, {DateTime? playedAt}) async {
    final song = _songs[songId];
    if (song == null) return;
    _songs[songId] = song.copyWith(
      playCount: song.playCount + 1,
      lastPlayedAt: playedAt ?? DateTime.now(),
    );
  }

  @override
  Future<void> updateDownloadedPath(String songId, String? path) async {
    final song = _songs[songId];
    if (song == null) return;
    _songs[songId] = song.copyWith(downloadedPath: path);
  }

  @override
  Future<void> deleteSong(String id) async {
    _songs.remove(id);
  }
}

class _InMemoryPlaylistRepository implements PlaylistRepository {
  _InMemoryPlaylistRepository(this._songs);

  final _InMemorySongRepository _songs;
  final Map<String, Playlist> _playlists = {};
  final Map<String, List<PlaylistSong>> _entries = {};
  int _nextId = 0;

  @override
  Future<Playlist> createPlaylist({
    required String title,
    String description = '',
    String? id,
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    final playlist = Playlist(
      id: id ?? 'pl_${++_nextId}',
      title: title.trim(),
      description: description.trim(),
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    _playlists[playlist.id] = playlist;
    _entries[playlist.id] = [];
    return playlist;
  }

  @override
  Future<List<Playlist>> getAllPlaylists() async {
    final list = _playlists.values.toList()
      ..sort((a, b) {
        final byUpdated = b.updatedAt.compareTo(a.updatedAt);
        if (byUpdated != 0) return byUpdated;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    return list;
  }

  @override
  Future<List<PlaylistSummary>> getPlaylistSummaries() async {
    final playlists = await getAllPlaylists();
    final summaries = <PlaylistSummary>[];
    for (final pl in playlists) {
      final songs = await getSongsInPlaylist(pl.id);
      summaries.add(PlaylistSummary(
        playlist: pl,
        songCount: songs.length,
        firstArt: songs.isEmpty ? null : songs.first.thumbnail,
      ));
    }
    return summaries;
  }

  @override
  Future<List<PlaylistSummary>> getRecentlyPlayedPlaylists({int limit = 6}) async {
    final summaries = await getPlaylistSummaries();
    final withPlays = <(PlaylistSummary, int)>[];
    for (final summary in summaries) {
      final songs = await getSongsInPlaylist(summary.playlist.id);
      final maxPlayed = songs
          .map((s) => s.lastPlayedAt?.millisecondsSinceEpoch ?? 0)
          .fold<int>(0, (a, b) => a > b ? a : b);
      if (maxPlayed > 0) withPlays.add((summary, maxPlayed));
    }
    withPlays.sort((a, b) => b.$2.compareTo(a.$2));
    return withPlays.take(limit).map((e) => e.$1).toList();
  }

  @override
  Future<Playlist?> getPlaylistById(String id) async => _playlists[id];

  @override
  Future<void> updatePlaylist(Playlist playlist, {DateTime? now}) async {
    if (!_playlists.containsKey(playlist.id)) return;
    _playlists[playlist.id] = playlist.copyWith(
      title: playlist.title.trim(),
      description: playlist.description.trim(),
      updatedAt: now ?? DateTime.now(),
    );
  }

  @override
  Future<void> deletePlaylist(String id) async {
    _playlists.remove(id);
    _entries.remove(id);
  }

  @override
  Future<List<Song>> getSongsInPlaylist(String playlistId) async {
    final entries = [...(_entries[playlistId] ?? const <PlaylistSong>[])]
      ..sort((a, b) => a.position.compareTo(b.position));
    final result = <Song>[];
    for (final entry in entries) {
      final song = await _songs.getSongById(entry.songId);
      if (song != null) result.add(song);
    }
    return result;
  }

  @override
  Future<void> addSongToPlaylist(String playlistId, String songId) async {
    final list = _entries[playlistId];
    if (list == null) return;
    if (list.any((e) => e.songId == songId)) return;
    list.add(PlaylistSong(playlistId: playlistId, songId: songId, position: list.length));
    final pl = _playlists[playlistId];
    if (pl != null) {
      _playlists[playlistId] = pl.copyWith(updatedAt: DateTime.now());
    }
  }

  @override
  Future<void> removeSongFromPlaylist(String playlistId, String songId) async {
    final list = _entries[playlistId];
    if (list == null) return;
    list.removeWhere((e) => e.songId == songId);
    for (var i = 0; i < list.length; i++) {
      list[i] = list[i].copyWith(position: i);
    }
    final pl = _playlists[playlistId];
    if (pl != null) {
      _playlists[playlistId] = pl.copyWith(updatedAt: DateTime.now());
    }
  }

  @override
  Future<int?> removeSongForUndo(String playlistId, String songId) async {
    final list = _entries[playlistId];
    if (list == null) return null;
    final idx = list.indexWhere((e) => e.songId == songId);
    if (idx < 0) return null;
    final removed = list.removeAt(idx);
    return removed.position;
  }

  @override
  Future<void> restoreSongToPlaylist(String playlistId, String songId, int position) async {
    final list = _entries[playlistId];
    if (list == null) return;
    for (var i = 0; i < list.length; i++) {
      if (list[i].position >= position) {
        list[i] = list[i].copyWith(position: list[i].position + 1);
      }
    }
    list.add(PlaylistSong(playlistId: playlistId, songId: songId, position: position));
    list.sort((a, b) => a.position.compareTo(b.position));
  }

  @override
  Future<void> reorderPlaylistSongs(String playlistId, List<String> orderedSongIds) async {
    final list = _entries[playlistId];
    if (list == null) return;
    final byId = {for (final e in list) e.songId: e};
    _entries[playlistId] = [
      for (var i = 0; i < orderedSongIds.length; i++)
        if (byId.containsKey(orderedSongIds[i])) byId[orderedSongIds[i]]!.copyWith(position: i),
    ];
    final pl = _playlists[playlistId];
    if (pl != null) {
      _playlists[playlistId] = pl.copyWith(updatedAt: DateTime.now());
    }
  }
}

void main() {
  group('Song model', () {
    test('toMap and fromMap roundtrip preserves all fields', () {
      final playedAt = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      final song = Song(
        id: 'yt_dQw4w9WgXcQ',
        source: SongSource.youtube,
        youtubeId: 'dQw4w9WgXcQ',
        path: null,
        title: 'Never Gonna Give You Up',
        artist: 'Rick Astley',
        duration: const Duration(seconds: 213),
        thumbnail: 'https://example.com/thumb.jpg',
        codec: 'OPUS',
        bitrate: 160,
        size: 4200000,
        downloadedPath: '/data/aone/rick.opus',
        liked: true,
        playCount: 7,
        lastPlayedAt: playedAt,
      );

      final map = song.toMap();
      final decoded = Song.fromMap(map);

      expect(decoded, equals(song));
      expect(map['liked'], 1);
      expect(map['source'], 'youtube');
      expect(map['duration_ms'], 213000);
      expect(decoded.isAvailableOffline, isTrue);
    });

    test('Song.fromYtTrack creates a youtube Song', () {
      const track = YtTrack(
        id: 'abc123def45',
        title: 'Midnight Drive',
        artist: 'Synth Wave',
        duration: Duration(minutes: 3, seconds: 25),
        thumbnail: 'https://example.com/art.png',
      );

      final song = Song.fromYtTrack(track);

      expect(song.id, 'yt_abc123def45');
      expect(song.source, SongSource.youtube);
      expect(song.youtubeId, 'abc123def45');
      expect(song.title, 'Midnight Drive');
      expect(song.artist, 'Synth Wave');
      expect(song.duration, const Duration(minutes: 3, seconds: 25));
      expect(song.thumbnail, 'https://example.com/art.png');
      expect(song.isAvailableOffline, isFalse);
    });

    test('copyWith allows clearing nullable fields', () {
      final song = Song(
        id: 'local_1',
        source: SongSource.local,
        path: '/music/track.mp3',
        title: 'Track',
        artist: 'Artist',
        duration: const Duration(minutes: 2),
        downloadedPath: '/downloads/track.mp3',
        lastPlayedAt: DateTime.fromMillisecondsSinceEpoch(1000),
      );

      final cleared = song.copyWith(downloadedPath: null, lastPlayedAt: null);
      expect(cleared.downloadedPath, isNull);
      expect(cleared.lastPlayedAt, isNull);
      expect(cleared.isAvailableOffline, isTrue);
    });

    test('SongSource.fromValue throws on unknown source', () {
      expect(() => SongSource.fromValue('spotify'), throwsArgumentError);
    });
  });

  group('Playlist & PlaylistSong models', () {
    test('Playlist toMap and fromMap roundtrip', () {
      final created = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      final updated = DateTime.fromMillisecondsSinceEpoch(1700000060000);
      final playlist = Playlist(
        id: 'pl_1',
        title: 'Late Night Resonance',
        description: 'Calm tracks for coding',
        createdAt: created,
        updatedAt: updated,
      );

      final decoded = Playlist.fromMap(playlist.toMap());
      expect(decoded, equals(playlist));
    });

    test('PlaylistSong toMap and fromMap roundtrip', () {
      const entry = PlaylistSong(
        playlistId: 'pl_1',
        songId: 'yt_123',
        position: 2,
      );

      final decoded = PlaylistSong.fromMap(entry.toMap());
      expect(decoded, equals(entry));
    });
  });

  group('Riverpod providers and repositories', () {
    late _InMemorySongRepository songRepo;
    late _InMemoryPlaylistRepository playlistRepo;
    late ProviderContainer container;

    const songA = Song(
      id: 'local_a',
      source: SongSource.local,
      path: '/music/a.mp3',
      title: 'Alpha',
      artist: 'Artist 1',
      duration: Duration(seconds: 180),
    );
    const songB = Song(
      id: 'yt_b',
      source: SongSource.youtube,
      youtubeId: 'bbbbbbbbbbb',
      title: 'Beta',
      artist: 'Artist 2',
      duration: Duration(seconds: 210),
    );
    const songC = Song(
      id: 'yt_c',
      source: SongSource.youtube,
      youtubeId: 'ccccccccccc',
      title: 'Gamma',
      artist: 'Artist 3',
      duration: Duration(seconds: 240),
    );

    setUp(() {
      songRepo = _InMemorySongRepository();
      playlistRepo = _InMemoryPlaylistRepository(songRepo);
      container = ProviderContainer(
        overrides: [
          songRepositoryProvider.overrideWithValue(songRepo),
          playlistRepositoryProvider.overrideWithValue(playlistRepo),
        ],
      );
    });

    tearDown(() => container.dispose());

    test('upsert, like, recordPlay, and delete update songs and liked providers', () async {
      await container.read(songsProvider.notifier).upsert(songA);
      await container.read(songsProvider.notifier).upsert(songB);
      expect(await container.read(songsProvider.future), [songA, songB]);
      expect(await container.read(likedSongsProvider.future), isEmpty);

      await container.read(songsProvider.notifier).toggleLiked(songB.id, liked: true);
      final liked = await container.read(likedSongsProvider.future);
      expect(liked.map((s) => s.id), [songB.id]);

      final playedTime = DateTime.fromMillisecondsSinceEpoch(1700001000000);
      await container.read(songsProvider.notifier).recordPlay(songA.id, playedAt: playedTime);
      await container.read(songsProvider.notifier).recordPlay(songA.id, playedAt: playedTime.add(const Duration(minutes: 5)));

      final updatedA = await songRepo.getSongById(songA.id);
      expect(updatedA?.playCount, 2);
      expect(updatedA?.lastPlayedAt, playedTime.add(const Duration(minutes: 5)));

      final mostPlayed = await songRepo.getMostPlayedSongs();
      expect(mostPlayed.map((s) => s.id), [songA.id]);

      await container.read(songsProvider.notifier).delete(songB.id);
      expect(await container.read(likedSongsProvider.future), isEmpty);
      expect((await container.read(songsProvider.future)).map((s) => s.id), [songA.id]);
    });

    test('playlist CRUD, ordered songs, duplicate prevention, reorder, and remove', () async {
      await songRepo.upsertSongs([songA, songB, songC]);

      final playlist = await container.read(playlistsProvider.notifier).create(
            title: 'Focus',
            description: 'Deep work',
          );
      expect((await container.read(playlistsProvider.future)).single.title, 'Focus');

      await container.read(playlistsProvider.notifier).addSong(playlist.id, songB.id);
      await container.read(playlistsProvider.notifier).addSong(playlist.id, songA.id);
      await container.read(playlistsProvider.notifier).addSong(playlist.id, songC.id);
      // Duplicate add should be ignored.
      await container.read(playlistsProvider.notifier).addSong(playlist.id, songA.id);

      var songs = await container.read(playlistSongsProvider(playlist.id).future);
      expect(songs.map((s) => s.id).toList(), [songB.id, songA.id, songC.id]);

      await container.read(playlistsProvider.notifier).reorder(playlist.id, [songC.id, songB.id, songA.id]);
      songs = await container.read(playlistSongsProvider(playlist.id).future);
      expect(songs.map((s) => s.id).toList(), [songC.id, songB.id, songA.id]);

      await container.read(playlistsProvider.notifier).removeSong(playlist.id, songB.id);
      songs = await container.read(playlistSongsProvider(playlist.id).future);
      expect(songs.map((s) => s.id).toList(), [songC.id, songA.id]);

      await container.read(playlistsProvider.notifier).rename(playlist, title: 'Late Night', description: 'Chill');
      final renamed = (await container.read(playlistsProvider.future)).single;
      expect(renamed.title, 'Late Night');
      expect(renamed.description, 'Chill');

      await container.read(playlistsProvider.notifier).delete(playlist.id);
      expect(await container.read(playlistsProvider.future), isEmpty);
      expect(await container.read(playlistSongsProvider(playlist.id).future), isEmpty);
    });
  });
}
