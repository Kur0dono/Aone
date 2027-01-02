import 'package:aone/core/theme/app_theme.dart';
import 'package:aone/data/models/playlist.dart';
import 'package:aone/data/models/song.dart';
import 'package:aone/data/repositories/playlist_repository.dart';
import 'package:aone/data/repositories/song_repository.dart';
import 'package:aone/features/playlist/providers/playlist_validation.dart';
import 'package:aone/features/playlist/screens/new_playlist_screen.dart';
import 'package:aone/features/playlist/screens/playlist_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSongsNotifier extends SongsNotifier {
  _FakeSongsNotifier(this._songs);
  final List<Song> _songs;

  @override
  Future<List<Song>> build() async => _songs;
}

class _FakePlaylistsNotifier extends PlaylistsNotifier {
  _FakePlaylistsNotifier({List<Playlist>? initial, Map<String, List<String>>? members})
      : _playlists = [...?initial],
        _members = members ?? {};

  final List<Playlist> _playlists;
  final Map<String, List<String>> _members;
  int _nextId = 0;

  @override
  Future<List<Playlist>> build() async => [..._playlists];

  @override
  Future<Playlist> create({required String title, String description = ''}) async {
    final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    final playlist = Playlist(
      id: 'pl_new_${++_nextId}',
      title: title,
      description: description,
      createdAt: now,
      updatedAt: now,
    );
    _playlists.add(playlist);
    _members[playlist.id] = [];
    state = AsyncData([..._playlists]);
    return playlist;
  }

  @override
  Future<void> rename(Playlist playlist, {required String title, String? description}) async {
    final idx = _playlists.indexWhere((p) => p.id == playlist.id);
    if (idx < 0) return;
    _playlists[idx] = playlist.copyWith(
      title: title,
      description: description ?? playlist.description,
    );
    state = AsyncData([..._playlists]);
  }

  @override
  Future<void> delete(String playlistId) async {
    _playlists.removeWhere((p) => p.id == playlistId);
    _members.remove(playlistId);
    state = AsyncData([..._playlists]);
  }

  @override
  Future<void> addSong(String playlistId, String songId) async {
    final list = _members.putIfAbsent(playlistId, () => []);
    if (!list.contains(songId)) list.add(songId);
  }
}

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  const song1 = Song(
    id: 'local_1',
    source: SongSource.local,
    path: '/music/one.mp3',
    title: 'First Track',
    artist: 'Artist One',
    duration: Duration(minutes: 3, seconds: 10),
  );
  const song2 = Song(
    id: 'local_2',
    source: SongSource.local,
    path: '/music/two.mp3',
    title: 'Second Track',
    artist: 'Artist Two',
    duration: Duration(minutes: 4, seconds: 5),
  );
  final playlist = Playlist(
    id: 'pl_1',
    title: 'Late Night Resonance',
    description: 'Calm tracks',
    createdAt: now,
    updatedAt: now,
  );

  group('playlist validation', () {
    test('validatePlaylistTitle trims, rejects blank, and caps length', () {
      expect(validatePlaylistTitle('   '), isNull);
      expect(validatePlaylistTitle('  Focus  '), 'Focus');
      final long = 'a' * (kPlaylistTitleMax + 20);
      expect(validatePlaylistTitle(long)?.length, kPlaylistTitleMax);
    });

    test('normalizePlaylistDescription trims and caps length', () {
      expect(normalizePlaylistDescription('  night vibes  '), 'night vibes');
      final long = 'b' * (kPlaylistDescriptionMax + 20);
      expect(normalizePlaylistDescription(long).length, kPlaylistDescriptionMax);
    });
  });

  testWidgets('NewPlaylistScreen validates blank title and creates playlist with picked songs', (tester) async {
    final notifier = _FakePlaylistsNotifier();
    String? createdId;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          songsProvider.overrideWith(() => _FakeSongsNotifier([song1, song2])),
          playlistsProvider.overrideWith(() => notifier),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: NewPlaylistScreen(onCreated: (id) => createdId = id),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Playlist'));
    await tester.pump();
    expect(find.text('GIVE YOUR PLAYLIST A TITLE'), findsOneWidget);
    expect(createdId, isNull);

    await tester.enterText(find.byType(TextField).at(0), 'Road Trip');
    await tester.enterText(find.byType(TextField).at(1), 'Songs for driving');
    await tester.tap(find.text('First Track'));
    await tester.pump();
    expect(find.text('1 added'), findsOneWidget);

    await tester.tap(find.text('Create Playlist'));
    await tester.pumpAndSettle();

    expect(createdId, 'pl_new_1');
    expect(notifier._playlists.single.title, 'Road Trip');
    expect(notifier._playlists.single.description, 'Songs for driving');
    expect(notifier._members['pl_new_1'], [song1.id]);
  });

  testWidgets('PlaylistScreen lists songs, plays all, edits details, and confirms delete', (tester) async {
    final notifier = _FakePlaylistsNotifier(
      initial: [playlist],
      members: {playlist.id: [song1.id, song2.id]},
    );
    List<Song>? playedQueue;
    int? playedIndex;
    var deletedCalled = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playlistsProvider.overrideWith(() => notifier),
          playlistSongsProvider(playlist.id).overrideWith((ref) async => [song1, song2]),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: PlaylistScreen(
            playlistId: playlist.id,
            onPlayQueue: (songs, index) {
              playedQueue = songs;
              playedIndex = index;
            },
            onDeleted: () => deletedCalled = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Late Night Resonance'), findsOneWidget);
    expect(find.text('Calm tracks'), findsOneWidget);
    expect(find.text('First Track'), findsOneWidget);
    expect(find.text('Second Track'), findsOneWidget);

    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(playedQueue?.map((s) => s.id).toList(), [song1.id, song2.id]);
    expect(playedIndex, 0);

    // Edit name and description.
    await tester.tap(find.byTooltip('Edit details'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Midnight Focus');
    await tester.enterText(find.byType(TextField).at(1), 'Updated description');
    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pumpAndSettle();
    expect(find.text('Midnight Focus'), findsOneWidget);
    expect(find.text('Updated description'), findsOneWidget);

    // Delete with confirmation (cancel first, then confirm).
    await tester.tap(find.byTooltip('Edit details'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete Playlist'));
    await tester.pumpAndSettle();
    expect(find.text('Delete "Midnight Focus"?'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(deletedCalled, isFalse);

    await tester.tap(find.text('Delete Playlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(deletedCalled, isTrue);
    expect(notifier._playlists, isEmpty);
  });
}
