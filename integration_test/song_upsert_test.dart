import 'package:aone/data/models/song.dart';
import 'package:aone/data/repositories/playlist_repository.dart';
import 'package:aone/data/repositories/song_repository.dart';
import 'package:aone/data/services/aone_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// Runs against the real SQLite database on a phone or emulator:
//   flutter test integration_test/song_upsert_test.dart
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late String dbPath;
  late AoneDatabase aoneDb;
  late SqfliteSongRepository songRepo;
  late SqflitePlaylistRepository playlistRepo;

  setUp(() async {
    dbPath = p.join(
      await getDatabasesPath(),
      'test_upsert_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    aoneDb = AoneDatabase(customPath: dbPath);
    songRepo = SqfliteSongRepository(aoneDb);
    playlistRepo = SqflitePlaylistRepository(aoneDb);
  });

  tearDown(() async {
    await aoneDb.close();
    await deleteDatabase(dbPath);
  });

  testWidgets('upsertSong and upsertSongs keep likes, plays, metadata, and playlist links', (tester) async {
    final addedAt = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    final playedAt = DateTime.fromMillisecondsSinceEpoch(1700005000000);
    final original = Song(
      id: 'local_track_1',
      source: SongSource.local,
      path: '/music/track1.mp3',
      title: 'Original Title',
      artist: 'Original Artist',
      duration: const Duration(minutes: 3, seconds: 15),
      codec: 'MP3',
      bitrate: 192,
      size: 4800000,
      addedAt: addedAt,
    );

    await songRepo.upsertSong(original);
    await songRepo.setLiked(original.id, liked: true);
    await songRepo.recordPlay(original.id, playedAt: playedAt);
    await songRepo.updateDownloadedPath(original.id, '/downloads/track1.mp3');

    final playlist = await playlistRepo.createPlaylist(title: 'Favorites');
    await playlistRepo.addSongToPlaylist(playlist.id, original.id);

    // Re-save the same song with fresh default user fields.
    final rescanned = Song(
      id: original.id,
      source: SongSource.local,
      path: '/music/track1.mp3',
      title: 'Updated Title',
      artist: 'Updated Artist',
      duration: const Duration(minutes: 3, seconds: 15),
      codec: 'FLAC',
      bitrate: 900,
      size: 18000000,
      liked: false,
      playCount: 0,
      lastPlayedAt: null,
      addedAt: null,
      downloadedPath: null,
    );

    await songRepo.upsertSong(rescanned);

    var saved = await songRepo.getSongById(original.id);
    expect(saved, isNotNull);
    expect(saved!.title, 'Updated Title');
    expect(saved.artist, 'Updated Artist');
    expect(saved.codec, 'FLAC');
    expect(saved.bitrate, 900);
    expect(saved.liked, isTrue);
    expect(saved.playCount, 1);
    expect(saved.lastPlayedAt, playedAt);
    expect(saved.addedAt, addedAt);
    expect(saved.downloadedPath, '/downloads/track1.mp3');

    var playlistSongs = await playlistRepo.getSongsInPlaylist(playlist.id);
    expect(playlistSongs.map((s) => s.id).toList(), [original.id]);

    // Also verify upsertSongs preserves everything on conflict.
    await songRepo.upsertSongs([rescanned.copyWith(title: 'Batch Updated Title')]);

    saved = await songRepo.getSongById(original.id);
    expect(saved!.title, 'Batch Updated Title');
    expect(saved.liked, isTrue);
    expect(saved.playCount, 1);
    expect(saved.lastPlayedAt, playedAt);
    expect(saved.addedAt, addedAt);
    expect(saved.downloadedPath, '/downloads/track1.mp3');

    playlistSongs = await playlistRepo.getSongsInPlaylist(playlist.id);
    expect(playlistSongs.map((s) => s.id).toList(), [original.id]);
  });
}
