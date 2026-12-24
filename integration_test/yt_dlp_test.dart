import 'package:aone/data/services/yt_dlp_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

// Runs real yt-dlp on a phone or emulator (needs internet):
//   flutter test integration_test/yt_dlp_test.dart
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final yt = YtDlpService();

  testWidgets('yt-dlp searches, finds related songs and resolves on the device', (tester) async {
    debugPrint('yt-dlp ${await yt.version()}');

    final results = await yt.search('daft punk get lucky');
    expect(results, isNotEmpty);
    expect(results.first.id.length, 11);

    final warm = Stopwatch()..start();
    await yt.search('the weeknd blinding lights');
    debugPrint('warm search: ${warm.elapsedMilliseconds} ms');
    expect(warm.elapsed, lessThan(const Duration(seconds: 5)));

    final similar = await yt.related(results.first.id);
    expect(similar, isNotEmpty);
    expect(similar.map((t) => t.id), isNot(contains(results.first.id)));

    final lookup = Stopwatch()..start();
    final stream = await yt.resolve(results.first.id);
    debugPrint('resolve: ${lookup.elapsedMilliseconds} ms, ${stream.codec} ${stream.bitrateKbps} kbps');
    expect(stream.url, startsWith('https://'));
  });
}
