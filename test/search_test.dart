import 'dart:async';

import 'package:aone/core/utils/format.dart';
import 'package:aone/data/models/song.dart';
import 'package:aone/data/models/yt_track.dart';
import 'package:aone/data/repositories/song_repository.dart';
import 'package:aone/data/services/player_service.dart';
import 'package:aone/data/services/yt_dlp_service.dart';
import 'package:aone/features/search/providers/search_provider.dart';
import 'package:aone/features/search/screens/search_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Answers searches with whatever [answer] returns, instead of running yt-dlp.
/// Link lookups return [stream] for the id and are recorded in [resolved].
class FakeYt extends YtDlpService {
  FakeYt(this.answer);
  Future<List<YtTrack>> Function(String query) answer;
  final resolved = <String>[];

  @override
  Future<List<YtTrack>> search(String query, {int limit = 10}) => answer(query);

  @override
  Future<YtStream> resolve(String videoId, {String? format}) async {
    resolved.add(videoId);
    return YtStream(
      track: YtTrack(
          id: videoId, title: 'Bohemian Rhapsody', artist: 'Queen', duration: const Duration(seconds: 355), thumbnail: ''),
      url: 'https://rr1.googlevideo.com/x',
      ext: 'm4a',
      codec: 'AAC',
      bitrateKbps: 129,
      sizeBytes: null,
      headers: const {},
    );
  }
}

/// Records what was played, and can send a message like the real player does when a song fails.
class FakePlayer implements PlayerService {
  final played = <Song>[];
  final errors = StreamController<String>.broadcast();

  @override
  Stream<String> get errorStream => errors.stream;

  @override
  Future<void> play(Song song) async => played.add(song);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The song table; only looks up [saved] songs.
class FakeSongs implements SongRepository {
  FakeSongs(this.saved);
  final List<Song> saved;

  @override
  Future<Song?> getSongById(String id) async => saved.where((song) => song.id == id).firstOrNull;

  @override
  Future<List<Song>> getAllSongs() async => saved;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

YtTrack track(String title) => YtTrack(
    id: 'id_$title', title: title, artist: 'Artist', duration: const Duration(seconds: 225), thumbnail: '');

void main() {
  test('formatDuration', () {
    expect(formatDuration(const Duration(seconds: 5)), '0:05');
    expect(formatDuration(const Duration(minutes: 3, seconds: 45)), '3:45');
    expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 9)), '1:02:09');
  });

  test('rate limiting is told apart from other errors', () {
    PlatformException err(String m) => PlatformException(code: 'YTDLP', message: m);
    expect(isRateLimited(err("Sign in to confirm you're not a bot")), isTrue);
    expect(isRateLimited(err('Unable to download API page: [Errno 7] No address')), isFalse);
  });

  test('blank search clears, and an older slow search cannot overwrite a newer one', () async {
    final slow = Completer<List<YtTrack>>();
    final yt = FakeYt((q) => q == 'old' ? slow.future : Future.value([track('new')]));
    final c = ProviderContainer(overrides: [ytDlpServiceProvider.overrideWithValue(yt)]);
    addTearDown(c.dispose);
    final notifier = c.read(searchProvider.notifier);
    await c.read(searchProvider.future);

    final old = notifier.search('old');
    await notifier.search('new');
    slow.complete([track('old')]);
    await old;
    expect((c.read(searchProvider).value! as TrackResults).tracks.single.title, 'new');

    await notifier.search('   ');
    expect(c.read(searchProvider).value, isNull);
  });

  Future<void> pumpSearch(WidgetTester tester, FakeYt yt, {String query = 'blinding lights'}) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [ytDlpServiceProvider.overrideWithValue(yt)],
      child: const MaterialApp(home: SearchScreen()),
    ));
    expect(find.text('Type a song name, or paste a YouTube link.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), query);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
  }

  testWidgets('shows results with title, artist and length', (tester) async {
    await pumpSearch(tester, FakeYt((q) async => [track('Blinding Lights'), track('Save Your Tears')]));

    expect(find.text('Top Results'), findsOneWidget);
    expect(find.text('Blinding Lights'), findsOneWidget);
    expect(find.text('Save Your Tears'), findsOneWidget);
    expect(find.text('3:45'), findsNWidgets(2));
    expect(find.text('Type a song name, or paste a YouTube link.'), findsNothing);
  });

  testWidgets('no results shows the no-songs message', (tester) async {
    await pumpSearch(tester, FakeYt((q) async => []));

    expect(find.text('No results. Try another name.'), findsOneWidget);
    expect(find.text('Top Results'), findsNothing);
  });

  testWidgets('a failed search shows the message, and Retry searches again', (tester) async {
    var calls = 0;
    await pumpSearch(tester, FakeYt((q) async {
      calls++;
      throw PlatformException(code: 'YTDLP', message: '[Errno 7] No address associated with hostname');
    }));

    expect(find.text("Couldn't reach YouTube. Check your connection and try again."), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('pasting a YouTube link looks it up at once and shows the link card', (tester) async {
    final yt = FakeYt((q) async => fail('a link must not be searched by name'));
    await tester.pumpWidget(ProviderScope(
      overrides: [ytDlpServiceProvider.overrideWithValue(yt)],
      child: const MaterialApp(home: SearchScreen()),
    ));

    await tester.enterText(find.byType(TextField), 'https://youtu.be/fJ9rUzIMcZQ'); // no search key pressed
    await tester.pump();

    expect(yt.resolved, ['fJ9rUzIMcZQ']);
    for (final text in ['DIRECT STREAM', 'AAC 129K', 'Bohemian Rhapsody', 'Queen', 'Play', 'Download']) {
      expect(find.text(text), findsOneWidget);
    }
  });

  for (final (link, message) in [
    ('https://soundcloud.com/artist/song', "Can't read this link, search by name instead"),
    ('https://www.youtube.com/playlist?list=PL123', "Playlist links aren't supported yet, paste a link to one song"),
  ]) {
    testWidgets('a link we cannot play shows a message without Retry: $link', (tester) async {
      final yt = FakeYt((q) async => fail('a link must not be searched by name'));
      await pumpSearch(tester, yt, query: link);

      expect(find.text(message), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(yt.resolved, isEmpty);
    });
  }

  Future<FakePlayer> pumpWithPlayer(WidgetTester tester, FakeYt yt, String typed,
      {List<Song> saved = const []}) async {
    final player = FakePlayer();
    addTearDown(player.errors.close);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ytDlpServiceProvider.overrideWithValue(yt),
        playerServiceProvider.overrideWithValue(player),
        songRepositoryProvider.overrideWithValue(FakeSongs(saved)),
      ],
      child: const MaterialApp(home: SearchScreen()),
    ));
    await tester.enterText(find.byType(TextField), typed);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    return player;
  }

  testWidgets('tapping a result plays only that song', (tester) async {
    final player = await pumpWithPlayer(tester, FakeYt((q) async => [track('One'), track('Two')]), 'numbers');

    await tester.tap(find.text('Two'));

    expect(player.played.single.title, 'Two');
    expect(player.played.single.youtubeId, 'id_Two');
  });

  testWidgets('a downloaded song plays from its file', (tester) async {
    final saved = Song.fromYtTrack(track('One')).copyWith(downloadedPath: '/music/one.m4a');
    final player = await pumpWithPlayer(tester, FakeYt((q) async => [track('One')]), 'numbers', saved: [saved]);
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    await tester.tap(find.text('One'));

    expect(player.played.single.downloadedPath, '/music/one.m4a');
  });

  testWidgets('Play on the link card plays the pasted song', (tester) async {
    final yt = FakeYt((q) async => fail('a link must not be searched by name'));
    final player = await pumpWithPlayer(tester, yt, 'https://youtu.be/fJ9rUzIMcZQ');

    await tester.tap(find.text('Play'));

    expect(player.played.single.youtubeId, 'fJ9rUzIMcZQ');
  });

  testWidgets('a song that fails to play shows the player message', (tester) async {
    final player = await pumpWithPlayer(tester, FakeYt((q) async => [track('One')]), 'numbers');
    await tester.tap(find.text('One'));

    player.errors.add('Couldn\'t play "One"');
    await tester.pump();
    await tester.pump();

    expect(find.text('Couldn\'t play "One"'), findsOneWidget);
  });
}
