import 'package:aone/data/services/youtube_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const id = 'fJ9rUzIMcZQ';

  test('video links of every kind give the video id', () {
    for (final link in [
      'https://www.youtube.com/watch?v=$id',
      'https://youtube.com/watch?v=$id&t=42s',
      'youtube.com/watch?v=$id',
      'https://youtu.be/$id',
      'youtu.be/$id?si=abc',
      'https://music.youtube.com/watch?v=$id&list=RDAMVM',
      'https://m.youtube.com/watch?v=$id',
      'https://www.youtube.com/shorts/$id',
      'https://www.youtube.com/live/$id',
      'https://www.youtube.com/embed/$id',
      '  https://youtu.be/$id  ',
    ]) {
      final kind = parseLink(link);
      expect(kind, isA<VideoLink>(), reason: link);
      expect((kind as VideoLink).id, id, reason: link);
    }
  });

  test('a playlist link without a video is a playlist', () {
    expect(parseLink('https://www.youtube.com/playlist?list=PL123'), isA<PlaylistLink>());
  });

  test('links we cannot play are told apart from plain words', () {
    expect(parseLink('https://soundcloud.com/artist/song'), isA<OtherLink>());
    expect(parseLink('www.example.com'), isA<OtherLink>());
    expect(parseLink('open.spotify.com/track/abc'), isA<OtherLink>());
    expect(parseLink('https://www.youtube.com/@QueenOfficial'), isA<OtherLink>());
    expect(parseLink('https://youtu.be/short'), isA<OtherLink>()); // not an 11-character id
    expect(parseLink('blinding lights'), isA<NotALink>());
    expect(parseLink('daft.punk'), isA<NotALink>());
    expect(parseLink('queen'), isA<NotALink>());
    expect(parseLink(''), isA<NotALink>());
  });
}
