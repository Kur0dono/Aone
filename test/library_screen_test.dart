import 'dart:typed_data';

import 'package:aone/core/theme/app_theme.dart';
import 'package:aone/data/models/playlist.dart';
import 'package:aone/data/models/song.dart';
import 'package:aone/data/repositories/song_repository.dart';
import 'package:aone/data/services/download_service.dart';
import 'package:aone/data/services/phone_songs_service.dart';
import 'package:aone/features/library/providers/library_provider.dart';
import 'package:aone/features/library/providers/phone_songs_provider.dart';
import 'package:aone/features/library/screens/library_screen.dart';
import 'package:aone/features/library/widgets/library_cards.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _StubPhoneSongsService implements PhoneSongsService {
  @override
  Future<bool> hasPermission() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<List<Song>?> querySongs() async => const [];

  @override
  Future<List<Song>?> scanSongs() async => const [];

  @override
  Future<Uint8List?> getArtwork(String artUri) async => null;

  @override
  bool isFileGone(String path) => false;
}

class _FixedPhoneSongsNotifier extends PhoneSongsNotifier {
  _FixedPhoneSongsNotifier(this._songs);
  final List<Song> _songs;

  @override
  PhoneSongsState build() => PhoneSongsState(
        checked: true,
        hasPermission: true,
        songs: _songs,
      );

  @override
  Future<void> checkPermission() async {}
}

Widget _wrapLibrary({
  List<Song> songs = const [],
  List<Song> liked = const [],
  List<Song> downloaded = const [],
  List<Song> local = const [],
  List<PlaylistSummary> playlists = const [],
}) {
  return ProviderScope(
    overrides: [
      songsProvider.overrideWith(() => _FixedSongsNotifier(songs)),
      likedSongsProvider.overrideWith((ref) async => liked),
      downloadedSongsProvider.overrideWith((ref) async => downloaded),
      localSongsProvider.overrideWith((ref) async => local),
      playlistSummariesProvider.overrideWith((ref) async => playlists),
      storageProvider.overrideWith((ref) async => (free: 40, total: 100)),
      phoneSongsServiceProvider.overrideWithValue(_StubPhoneSongsService()),
      phoneSongsProvider.overrideWith(() => _FixedPhoneSongsNotifier(local)),
    ],
    child: MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(body: LibraryScreen()),
    ),
  );
}

class _FixedSongsNotifier extends SongsNotifier {
  _FixedSongsNotifier(this._songs);
  final List<Song> _songs;

  @override
  Future<List<Song>> build() async => _songs;
}

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  const localSong = Song(
    id: 'local_1',
    source: SongSource.local,
    path: '/music/one.mp3',
    title: 'Phone Track',
    artist: 'Local Artist',
    duration: Duration(minutes: 3),
  );
  const downloadedSong = Song(
    id: 'yt_1',
    source: SongSource.youtube,
    youtubeId: '11111111111',
    title: 'Saved YouTube Track',
    artist: 'YT Artist',
    duration: Duration(minutes: 4),
    downloadedPath: '/downloads/one.m4a',
    liked: true,
  );
  final summary = PlaylistSummary(
    playlist: Playlist(
      id: 'pl_1',
      title: 'Late Night',
      description: 'Chill songs',
      createdAt: now,
      updatedAt: now,
    ),
    songCount: 2,
  );

  test('tracksLabel handles singular and plural counts', () {
    expect(tracksLabel(0), '0 tracks');
    expect(tracksLabel(1), '1 track');
    expect(tracksLabel(5), '5 tracks');
  });

  testWidgets('shows all four tabs and empty states when library is empty', (tester) async {
    await tester.pumpWidget(_wrapLibrary());
    await tester.pumpAndSettle();

    expect(find.text('All'), findsOneWidget);
    expect(find.text('Playlists'), findsOneWidget);
    expect(find.text('Downloaded'), findsWidgets);
    expect(find.text('On my phone'), findsWidgets);
    expect(find.text('No songs in your library yet'), findsOneWidget);

    await tester.tap(find.text('Playlists'));
    await tester.pumpAndSettle();
    expect(find.text('Liked Songs'), findsOneWidget);
    expect(find.text('No playlists yet'), findsOneWidget);

    await tester.tap(find.text('Downloaded'));
    await tester.pumpAndSettle();
    expect(find.text('0 Downloaded Tracks'), findsOneWidget);

    await tester.tap(find.text('On my phone'));
    await tester.pumpAndSettle();
    expect(find.text('No songs yet, try search'), findsOneWidget);
    expect(find.text('Scan Device'), findsWidgets);
  });

  testWidgets('All tab lists songs and Playlists tab puts Liked Songs first', (tester) async {
    await tester.pumpWidget(_wrapLibrary(
      songs: [localSong, downloadedSong],
      liked: [downloadedSong],
      downloaded: [downloadedSong],
      local: [localSong],
      playlists: [summary],
    ));
    await tester.pumpAndSettle();

    expect(find.text('All Songs'), findsOneWidget);
    expect(find.text('Phone Track'), findsOneWidget);
    expect(find.text('Saved YouTube Track'), findsOneWidget);

    await tester.tap(find.text('Playlists'));
    await tester.pumpAndSettle();

    final likedY = tester.getTopLeft(find.text('Liked Songs')).dy;
    final playlistY = tester.getTopLeft(find.text('Late Night')).dy;
    expect(likedY, lessThan(playlistY));
    expect(find.text('1 track'), findsOneWidget);
    expect(find.text('2 tracks'), findsOneWidget);
  });

  testWidgets('Downloaded and On my phone tabs show their matching songs', (tester) async {
    await tester.pumpWidget(_wrapLibrary(
      songs: [localSong, downloadedSong],
      downloaded: [downloadedSong],
      local: [localSong],
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Downloaded').first);
    await tester.pumpAndSettle();
    expect(find.text('Saved YouTube Track'), findsOneWidget);
    expect(find.text('Phone Track'), findsNothing);

    await tester.tap(find.text('On my phone').first);
    await tester.pumpAndSettle();
    expect(find.text('Phone Track'), findsOneWidget);
    expect(find.text('Saved YouTube Track'), findsNothing);
  });
}
