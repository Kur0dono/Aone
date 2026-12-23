import 'package:aone/data/models/song.dart';
import 'package:aone/data/services/play_queue.dart';
import 'package:flutter_test/flutter_test.dart';

Song _song(String id) => Song(
  id: id,
  source: SongSource.local,
  title: id,
  artist: 'a',
  duration: Duration.zero,
);

void main() {
  final songs = [_song('1'), _song('2'), _song('3')];

  test('next and previous stop at the ends', () {
    final queue = PlayQueue()..start(songs);
    expect(queue.previous(), false);
    expect(queue.next(), true);
    expect(queue.next(), true);
    expect(queue.next(), false);
    expect(queue.current!.id, '3');
  });

  test('repeat all wraps around', () {
    final queue = PlayQueue()
      ..start(songs, 2)
      ..cycleRepeat();
    expect(queue.next(), true);
    expect(queue.current!.id, '1');
  });

  test('shuffle keeps the current song and every other song', () {
    final queue = PlayQueue()
      ..start(songs, 1)
      ..toggleShuffle();
    expect(queue.current!.id, '2');
    expect(queue.upNext.map((s) => s.id).toSet(), {'1', '3'});
  });
}
