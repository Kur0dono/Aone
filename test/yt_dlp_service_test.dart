import 'dart:convert';

import 'package:aone/data/services/yt_dlp_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Fakes the Android side, so this checks only how Dart reads yt-dlp's answers.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('aone/ytdlp');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final track = {
    'id': 'fJ9rUzIMcZQ',
    'title': 'Bohemian Rhapsody',
    'artist': 'Queen',
    'duration': 355,
    'thumbnail': 'https://i.ytimg.com/vi/fJ9rUzIMcZQ/mqdefault.jpg',
  };

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('search sends the query and reads the results', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'search');
      expect(call.arguments, {'query': 'queen', 'limit': 10});
      return jsonEncode([track]);
    });

    final results = await YtDlpService().search('queen');

    expect(results.single.id, 'fJ9rUzIMcZQ');
    expect(results.single.artist, 'Queen');
    expect(results.single.duration, const Duration(seconds: 355));
  });

  test('resolve reads the stream, with a missing file size', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => jsonEncode({
          ...track,
          'url': 'https://rr1.googlevideo.com/videoplayback?x=1',
          'ext': 'm4a',
          'acodec': 'AAC',
          'abr': 130,
          'filesize': null,
          'headers': {'User-Agent': 'Mozilla/5.0'},
        }));

    final s = await YtDlpService().resolve('fJ9rUzIMcZQ');

    expect(s.url, startsWith('https://'));
    expect(s.codec, 'AAC');
    expect(s.sizeBytes, isNull);
    expect(s.headers['User-Agent'], 'Mozilla/5.0');
  });

  test('a yt-dlp error reaches the caller', () async {
    messenger.setMockMethodCallHandler(
        channel, (call) async => throw PlatformException(code: 'YTDLP', message: 'Video unavailable'));

    expect(YtDlpService().resolve('xxxxxxxxxxx'),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'YTDLP')));
  });
}
