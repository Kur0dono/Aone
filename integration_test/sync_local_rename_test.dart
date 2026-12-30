import 'package:aone/data/models/song.dart';
import 'package:aone/data/repositories/playlist_repository.dart';
import 'package:aone/data/repositories/song_repository.dart';
import 'package:aone/data/services/aone_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// Runs against the real SQLite database on a phone or emulator:
//   flutter test integration_test/sync_local_rename_test.dart
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late String dbPath;
  late AoneDatabase aoneDb;
  late SqfliteSongRepository songRepo;
  late SqflitePlaylistRepository playlistRepo;

  setUp(() async {
    dbPath = p.join(
      await getDatabasesPath(),
      'test_rename_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    aoneDb = AoneDatabase(customPath: dbPath);
    songRepo = SqfliteSongRepository(aoneDb);
    playlistRepo = SqflitePlaylistRepository(aoneDb);
  });

  tearDown(() async {
    await aoneDb.close();
    await deleteDatabase(dbPath);
  });

  testWidgets('syncLocalSongs keeps a renamed song, its like, and its playlist link', (tester) async {
    const oldPath = '/music/old_name.mp3';
    const newPath = '/music/new_name.mp3';
    final original = Song(
      id: 'local_1',
      source: SongSource.local,
      path: oldPath,
      title: 'Old Name',
      artist: 'Artist',
      duration: const Duration(minutes: 3),
    );

    await songRepo.upsertSong(original);
    await songRepo.setLiked(original.id, liked: true);
    final playlist = await playlistRepo.createPlaylist(title: 'Favorites');
    await playlistRepo.addSongToPlaylist(playlist.id, original.id);

    final renamed = original.copyWith(path: newPath, title: 'New Name', liked: false);
    await songRepo.syncLocalSongs(
      [renamed],
      isGone: (path) => path == oldPath,
    );

    final saved = await songRepo.getSongById(original.id);
    expect(saved, isNotNull);
    expect(saved!.path, newPath);
    expect(saved.title, 'New Name');
    expect(saved.liked, isTrue);

    final playlistSongs = await playlistRepo.getSongsInPlaylist(playlist.id);
    expect(playlistSongs.map((s) => s.id).toList(), [original.id]);
  });
}
