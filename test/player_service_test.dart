import 'package:aone/data/models/song.dart';
import 'package:aone/data/models/yt_track.dart';
import 'package:aone/data/services/player_service.dart';
import 'package:aone/data/services/yt_dlp_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeYt extends YtDlpService {
  @override
  Future<YtStream> resolve(String id, {String? format}) async => YtStream(
    track: YtTrack(
      id: id,
      title: 't',
      artist: 'a',
      duration: Duration.zero,
      thumbnail: '',
    ),
    url: 'https://example.com/$id.m4a',
    ext: 'm4a',
    codec: 'AAC',
    bitrateKbps: 128,
    sizeBytes: null,
    headers: const {'User-Agent': 'test'},
  );
}

const _youtube = Song(
  id: 'yt_abc',
  source: SongSource.youtube,
  youtubeId: 'abc',
  title: 'Title',
  artist: 'Artist',
  duration: Duration(minutes: 3),
);

void main() {
  test('a YouTube song gets a fresh link with its headers', () async {
    final source = await audioSourceFor(_youtube, _FakeYt());
    expect(source.uri.toString(), 'https://example.com/abc.m4a');
    expect(source.headers, {'User-Agent': 'test'});
  });

  test('a downloaded song plays from the file', () async {
    final source = await audioSourceFor(
      _youtube.copyWith(downloadedPath: '/music/abc.m4a'),
      _FakeYt(),
    );
    expect(source.uri.scheme, 'file');
  });

  test('a phone song uses its content URI', () async {
    const song = Song(
      id: 'local_1',
      source: SongSource.local,
      contentUri: 'content://media/external/audio/media/1',
      title: 'Title',
      artist: 'Artist',
      duration: Duration(minutes: 3),
    );
    final source = await audioSourceFor(song, _FakeYt());
    expect(source.uri.toString(), 'content://media/external/audio/media/1');
  });
}
