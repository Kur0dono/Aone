import 'package:aone/core/theme/app_theme.dart';
import 'package:aone/data/models/song.dart';
import 'package:aone/data/repositories/song_repository.dart';
import 'package:aone/data/services/phone_songs_service.dart';
import 'package:aone/features/library/providers/phone_songs_provider.dart';
import 'package:aone/features/library/widgets/on_my_phone_tab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakePhoneSongsService implements PhoneSongsService {
  _FakePhoneSongsService({
    this.granted = false,
    this.songs = const [],
    Set<String>? gonePaths,
  }) : gonePaths = gonePaths ?? {};

  bool granted;
  List<Song> songs;
  Set<String> gonePaths;
  int queryCalls = 0;

  @override
  Future<bool> hasPermission() async => granted;

  @override
  Future<bool> requestPermission() async {
    granted = true;
    return granted;
  }

  @override
  Future<List<Song>> querySongs() async {
    queryCalls += 1;
    return songs;
  }

  @override
  bool isFileGone(String path) => gonePaths.contains(path);
}

class _FakeSongRepository implements SongRepository {
  final Map<String, Song> _songs = {};
  int syncLocalCalls = 0;

  @override
  Future<void> upsertSong(Song song) async => _songs[song.id] = song;

  @override
  Future<void> upsertSongs(List<Song> songs) async {
    for (final s in songs) {
      _songs[s.id] = s;
    }
  }

  @override
  Future<void> syncLocalSongs(List<Song> scanned, {bool Function(String path)? isGone}) async {
    syncLocalCalls += 1;
    final checkGone = isGone ?? (_) => false;
    for (final s in scanned) {
      _songs[s.id] = s;
    }
    final keep = scanned.map((s) => s.path).whereType<String>().toSet();
    final removeIds = _songs.values
        .where((s) => s.source == SongSource.local && s.path != null && !keep.contains(s.path) && checkGone(s.path!))
        .map((s) => s.id)
        .toList();
    for (final id in removeIds) {
      _songs.remove(id);
    }
  }

  @override
  Future<Song?> getSongById(String id) async => _songs[id];

  @override
  Future<List<Song>> getAllSongs() async => _songs.values.toList();

  @override
  Future<List<Song>> getSongsBySource(SongSource source) async =>
      _songs.values.where((s) => s.source == source).toList();

  @override
  Future<List<Song>> getLocalSongs({PhoneSort sort = PhoneSort.recent}) async {
    final list = _songs.values.where((s) => s.source == SongSource.local).toList();
    list.sort((a, b) => switch (sort) {
          PhoneSort.recent =>
            (b.addedAt?.millisecondsSinceEpoch ?? 0).compareTo(a.addedAt?.millisecondsSinceEpoch ?? 0),
          PhoneSort.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          PhoneSort.artist => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
          PhoneSort.size => (b.size ?? 0).compareTo(a.size ?? 0),
        });
    return list;
  }

  @override
  Future<List<Song>> searchLibrary(String query, {int limit = 50}) async => const [];

  @override
  Future<List<Song>> getDownloadedSongs() async => const [];

  @override
  Future<List<Song>> getLikedSongs() async => const [];

  @override
  Future<List<Song>> getRecentSongs({int limit = 20}) async => const [];

  @override
  Future<List<Song>> getMostPlayedSongs({int limit = 20}) async => const [];

  @override
  Future<void> setLiked(String songId, {required bool liked}) async {}

  @override
  Future<void> recordPlay(String songId, {DateTime? playedAt}) async {}

  @override
  Future<void> updateDownloadedPath(String songId, String? path) async {}

  @override
  Future<void> deleteSong(String id) async => _songs.remove(id);
}

void main() {
  final songA = Song(
    id: 'local_1',
    source: SongSource.local,
    path: '/music/alpha.mp3',
    title: 'Alpha',
    artist: 'Zeta',
    duration: const Duration(minutes: 3, seconds: 10),
    codec: 'MP3',
    size: 4200000,
    addedAt: DateTime.fromMillisecondsSinceEpoch(1000),
  );
  final songB = Song(
    id: 'local_2',
    source: SongSource.local,
    path: '/music/beta.flac',
    title: 'Beta',
    artist: 'Aaron',
    duration: const Duration(minutes: 4, seconds: 5),
    codec: 'FLAC',
    size: 28000000,
    addedAt: DateTime.fromMillisecondsSinceEpoch(2000),
  );

  test('codecFromExtension maps supported audio formats', () {
    expect(codecFromExtension('mp3'), 'MP3');
    expect(codecFromExtension('.FLAC'), 'FLAC');
    expect(codecFromExtension('m4a'), 'AAC');
    expect(codecFromExtension('aac'), 'AAC');
    expect(codecFromExtension('opus'), 'OPUS');
    expect(codecFromExtension('ogg'), 'OPUS');
    expect(codecFromExtension('wav'), 'WAV');
    expect(codecFromExtension('txt'), isNull);
  });

  test('PhoneSongsNotifier checks permission, scans, saves, and sorts', () async {
    final service = _FakePhoneSongsService(granted: false, songs: [songA, songB]);
    final repo = _FakeSongRepository();
    final container = ProviderContainer(
      overrides: [
        phoneSongsServiceProvider.overrideWithValue(service),
        songRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    await container.read(phoneSongsProvider.notifier).checkPermission();
    expect(container.read(phoneSongsProvider).hasPermission, isFalse);

    await container.read(phoneSongsProvider.notifier).requestPermissionAndScan();
    var state = container.read(phoneSongsProvider);
    expect(state.hasPermission, isTrue);
    expect(service.queryCalls, 1);
    expect(repo.syncLocalCalls, 1);
    expect(state.songs.map((s) => s.id).toList(), [songB.id, songA.id]);
    expect(state.totalBytes, 32200000);

    await container.read(phoneSongsProvider.notifier).setSort(PhoneSort.title);
    state = container.read(phoneSongsProvider);
    expect(state.songs.map((s) => s.id).toList(), [songA.id, songB.id]);

    await container.read(phoneSongsProvider.notifier).setSort(PhoneSort.artist);
    state = container.read(phoneSongsProvider);
    expect(state.songs.map((s) => s.id).toList(), [songB.id, songA.id]);
  });

  test('scan removes deleted files but keeps songs on an unmounted SD card', () async {
    final sdCardSong = Song(
      id: 'local_sd',
      source: SongSource.local,
      path: '/storage/SDCARD/Music/keep.mp3',
      title: 'SD Song',
      artist: 'Artist',
      duration: const Duration(minutes: 3),
    );
    final service = _FakePhoneSongsService(
      granted: true,
      songs: [songB],
      gonePaths: {songA.path!},
    );
    final repo = _FakeSongRepository();
    await repo.upsertSongs([songA, songB, sdCardSong]);

    final container = ProviderContainer(
      overrides: [
        phoneSongsServiceProvider.overrideWithValue(service),
        songRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    await container.read(phoneSongsProvider.notifier).scan();
    final ids = container.read(phoneSongsProvider).songs.map((s) => s.id).toSet();
    expect(ids, {songB.id, sdCardSong.id});
    expect(ids, isNot(contains(songA.id)));
  });

  testWidgets('asks for permission with Allow Storage Access dialog and scans on Continue', (tester) async {
    final service = _FakePhoneSongsService(granted: false, songs: [songA]);
    final repo = _FakeSongRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          phoneSongsServiceProvider.overrideWithValue(service),
          songRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: OnMyPhoneTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Let Aone see your music'), findsOneWidget);
    await tester.tap(find.text('Allow access'));
    await tester.pumpAndSettle();

    expect(find.text('Allow Storage Access'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('MP3'), findsOneWidget);
    expect(find.text('4.2 MB'), findsOneWidget);
  });

  testWidgets('tapping a phone song passes queue and index to onPlayQueue', (tester) async {
    final service = _FakePhoneSongsService(granted: true, songs: [songA, songB]);
    final repo = _FakeSongRepository();
    await repo.upsertSongs([songA, songB]);

    List<Song>? playedList;
    int? playedIndex;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          phoneSongsServiceProvider.overrideWithValue(service),
          songRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: OnMyPhoneTab(
              onPlayQueue: (songs, index) {
                playedList = songs;
                playedIndex = index;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Alpha'));
    await tester.pump();

    expect(playedList?.map((s) => s.id).toList(), [songB.id, songA.id]);
    expect(playedIndex, 1);
  });

  testWidgets('shows empty state when permission is granted and no songs exist', (tester) async {
    final service = _FakePhoneSongsService(granted: true, songs: const []);
    final repo = _FakeSongRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          phoneSongsServiceProvider.overrideWithValue(service),
          songRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: OnMyPhoneTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No songs yet, try search'), findsOneWidget);
    expect(find.textContaining('Music, Download, and Telegram'), findsOneWidget);
  });
}
