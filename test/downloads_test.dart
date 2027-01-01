import 'dart:async';

import 'package:aone/app/app_shell.dart';
import 'package:aone/core/theme/app_theme.dart';
import 'package:aone/core/widgets/download_button.dart';
import 'package:aone/data/models/song.dart';
import 'package:aone/data/repositories/song_repository.dart';
import 'package:aone/data/services/download_service.dart';
import 'package:aone/features/library/providers/library_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Downloads finish when the test completes [file]; "deleted" files are only recorded.
class FakeDownloads implements DownloadService {
  late var file = Completer<DownloadedFile>(); // late: made inside the test, so its fake clock runs it
  void Function(double? progress)? onProgress;
  int free = 5000000000;
  final started = <String>[];
  final deleted = <String>[];
  final gone = <String>{};

  @override
  Future<DownloadedFile> download(String videoId, void Function(double? progress) onProgress) {
    started.add(videoId);
    this.onProgress = onProgress;
    return file.future;
  }

  @override
  Future<StorageInfo> storage() async => (free: free, total: 128000000000);

  @override
  Future<void> openStorageSettings() async {}

  @override
  Future<void> delete(String path) async => deleted.add(path);

  @override
  bool isGone(String path) => gone.contains(path);
}

/// The song table, in memory.
class FakeSongs implements SongRepository {
  FakeSongs([List<Song> songs = const []]) : rows = {for (final song in songs) song.id: song};
  final Map<String, Song> rows;

  @override
  Future<void> upsertSong(Song song) async => rows[song.id] = song;

  @override
  Future<void> updateDownloadedPath(String songId, String? path) async =>
      rows[songId] = rows[songId]!.copyWith(downloadedPath: path);

  @override
  Future<List<Song>> getAllSongs() async => rows.values.toList();

  @override
  Future<List<Song>> getDownloadedSongs() async => [
    for (final song in rows.values)
      if (song.downloadedPath != null) song,
  ];

  @override
  Future<List<Song>> getLikedSongs() async => const [];

  @override
  Future<List<Song>> getLocalSongs({PhoneSort sort = PhoneSort.recent}) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Song song(String name, {bool downloaded = false}) => Song(
  id: 'yt_$name',
  source: SongSource.youtube,
  youtubeId: name,
  title: name,
  artist: 'Artist',
  duration: const Duration(seconds: 200),
  size: downloaded ? 3400000 : null,
  downloadedPath: downloaded ? '/music/$name.m4a' : null,
);

void main() {
  late FakeDownloads service;
  late FakeSongs songs;

  setUp(() {
    service = FakeDownloads();
    songs = FakeSongs();
  });

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        downloadServiceProvider.overrideWithValue(service),
        songRepositoryProvider.overrideWithValue(songs),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('needs the real size, or a guess from the length, plus 50 MB', () {
    expect(estimateBytes(song('a', downloaded: true)), 3400000);
    expect(estimateBytes(song('a')), 200 * 16500);
    expect(hasSpaceFor(53400000, 3400000), isFalse);
    expect(hasSpaceFor(53400001, 3400000), isTrue);
  });

  test('a finished download is saved with its file and real format', () async {
    final c = container();
    c.listen(downloadStateProvider('a'), (_, _) {});
    final downloads = c.read(downloadsProvider.notifier);

    final done = downloads.start(song('a'));
    downloads.start(song('a')); // tapped twice
    expect(service.started, ['a']);
    service.onProgress!(0.5);
    expect((c.read(downloadStateProvider('a')) as Downloading).progress, 0.5);

    service.file.complete((path: '/music/a.m4a', codec: 'AAC', bitrateKbps: 129, sizeBytes: 3400000));
    await done;

    expect(c.read(downloadStateProvider('a')), isA<Downloaded>());
    final saved = songs.rows['yt_a']!;
    expect((saved.downloadedPath, saved.codec, saved.bitrate, saved.size), ('/music/a.m4a', 'AAC', 129, 3400000));

    await downloads.remove([saved]);
    await c.pump();
    expect(service.deleted, ['/music/a.m4a']);
    expect(songs.rows['yt_a']!.downloadedPath, isNull);
    c.listen(songsProvider, (_, _) {});
    await c.read(songsProvider.future);
    expect(c.read(downloadStateProvider('a')), isA<NotDownloaded>());
  });

  test('a failed download saves nothing and can be retried', () async {
    final c = container();
    final downloads = c.read(downloadsProvider.notifier);

    final failed = downloads.start(song('a'));
    service.file.completeError(PlatformException(code: 'YTDLP', message: 'no internet'));
    await failed;
    expect(c.read(downloadStateProvider('a')), isA<DownloadFailed>());
    expect(songs.rows, isEmpty);

    service.file = Completer();
    downloads.start(song('a'));
    expect(c.read(downloadStateProvider('a')), isA<Downloading>());
  });

  test('songs whose file was deleted outside the app stop being listed', () async {
    songs = FakeSongs([song('a', downloaded: true), song('b', downloaded: true)]);
    service.gone.add('/music/a.m4a');
    final c = container();
    c.listen(downloadedSongsProvider, (_, _) {});

    await c.read(downloadsProvider.notifier).forgetMissing(songs.rows.values.toList());

    expect((await c.read(downloadedSongsProvider.future)).single.id, 'yt_b');
    expect(songs.rows, contains('yt_a')); // the song itself stays
  });

  Future<void> pump(WidgetTester tester, Widget home) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        downloadServiceProvider.overrideWithValue(service),
        songRepositoryProvider.overrideWithValue(songs),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: home),
    ),
  );

  testWidgets('the button goes from arrow to ring to tick', (tester) async {
    await pump(tester, Scaffold(body: DownloadButton(song('a'))));

    await tester.tap(find.byTooltip('Download'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    service.file.complete((path: '/music/a.m4a', codec: 'AAC', bitrateKbps: 129, sizeBytes: 3400000));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets('a full phone shows Not Enough Storage and downloads nothing', (tester) async {
    service.free = 40000000;
    await pump(tester, Scaffold(body: DownloadButton(song('a'))));

    await tester.tap(find.byTooltip('Download'));
    await tester.pumpAndSettle();

    expect(find.text('Not Enough Storage'), findsOneWidget);
    expect(find.textContaining('3.3 MB required'), findsOneWidget);
    expect(find.text('99% used'), findsOneWidget);
    expect(service.started, isEmpty);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Not Enough Storage'), findsNothing);
  });

  testWidgets('Downloaded tab: select a song and remove it; Back ends a selection first', (tester) async {
    songs = FakeSongs([song('One', downloaded: true), song('Two', downloaded: true)]);
    await pump(tester, const AppShell());
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Downloaded').first);
    await tester.pumpAndSettle();
    expect(find.text('2 Downloaded Tracks'), findsOneWidget);
    expect(find.text('Music downloads (6.8 MB)'), findsOneWidget);

    await tester.longPress(find.text('One'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsNothing);
    expect(find.text('2 Downloaded Tracks'), findsOneWidget); // still on Library

    await tester.longPress(find.text('One'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove downloads'));
    await tester.pumpAndSettle();
    expect(find.text('Remove 1 track?'), findsOneWidget);
    expect(service.deleted, isEmpty); // not before confirming
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(service.deleted, ['/music/One.m4a']);
    expect(find.text('1 Downloaded Track'), findsOneWidget);
    expect(find.text('One'), findsNothing);
    expect(songs.rows, contains('yt_One')); // stays in the library
  });
}
