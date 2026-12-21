import 'package:aone/core/utils/format.dart';
import 'package:aone/core/widgets/song_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('formatSize uses decimal units', () {
    expect(formatSize(512000), '512 KB');
    expect(formatSize(4200000), '4.2 MB');
    expect(formatSize(1500000000), '1.5 GB');
  });

  test('qualityLabel shows the real codec and bitrate, or nothing', () {
    expect(qualityLabel('AAC', 129), 'AAC 129K');
    expect(qualityLabel('OPUS', null), 'OPUS');
    expect(qualityLabel(null, 128), isNull);
    expect(qualityLabel(' ', 128), isNull);
  });

  Future<void> pump(WidgetTester tester, SongRow row) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: row)));

  testWidgets('a full row shows every part and passes taps on', (tester) async {
    final taps = <String>[];
    await pump(
      tester,
      SongRow(
        title: 'Blinding Lights',
        artist: 'The Weeknd',
        duration: const Duration(minutes: 3, seconds: 45),
        codec: 'AAC',
        bitrateKbps: 129,
        sizeBytes: 4200000,
        trailing: const Icon(Icons.download_rounded),
        onTap: () => taps.add('tap'),
        onLongPress: () => taps.add('long'),
        onMore: () => taps.add('more'),
      ),
    );

    for (final text in ['Blinding Lights', 'The Weeknd', 'AAC 129K', '4.2 MB', '3:45']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(find.byIcon(Icons.download_rounded), findsOneWidget);

    await tester.tap(find.text('Blinding Lights'));
    await tester.longPress(find.text('Blinding Lights'));
    await tester.tap(find.byTooltip('More options'));
    expect(taps, ['tap', 'long', 'more']);
  });

  testWidgets('a minimal row leaves out the chip, length and options button', (tester) async {
    await pump(tester, SongRow(title: 'Song', artist: 'Artist', onTap: () {}));

    expect(find.text('Song'), findsOneWidget);
    expect(find.byTooltip('More options'), findsNothing);
    expect(find.textContaining(':'), findsNothing);
  });
}
