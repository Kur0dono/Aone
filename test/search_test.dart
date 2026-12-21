import 'dart:async';

import 'package:aone/core/utils/format_duration.dart';
import 'package:aone/data/models/yt_track.dart';
import 'package:aone/data/services/yt_dlp_service.dart';
import 'package:aone/features/search/providers/search_provider.dart';
import 'package:aone/features/search/screens/search_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Answers searches with whatever [answer] returns, instead of running yt-dlp.
class FakeYt extends YtDlpService {
  FakeYt(this.answer);
  Future<List<YtTrack>> Function(String query) answer;

  @override
  Future<List<YtTrack>> search(String query, {int limit = 10}) => answer(query);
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
    expect(c.read(searchProvider).value!.single.title, 'new');

    await notifier.search('   ');
    expect(c.read(searchProvider).value, isNull);
  });

  Future<void> pumpSearch(WidgetTester tester, FakeYt yt) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [ytDlpServiceProvider.overrideWithValue(yt)],
      child: const MaterialApp(home: SearchScreen()),
    ));
    expect(find.text('Type a song name, or paste a YouTube link.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'blinding lights');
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
}
