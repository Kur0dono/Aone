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

List<String> _ids(PlayQueue queue) => [for (final s in queue.upNext) s.id];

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
    expect(_ids(queue).toSet(), {'1', '3'});
  });

  test('a removed song stays removed after shuffle', () {
    final queue = PlayQueue()
      ..start(songs)
      ..removeUpNext(0)
      ..toggleShuffle()
      ..toggleShuffle();
    expect(_ids(queue), ['3']);
  });

  test('songs can be moved and jumped to', () {
    final queue = PlayQueue()
      ..start(songs)
      ..moveUpNext(1, 0);
    expect(_ids(queue), ['3', '2']);
    queue.jumpTo(1);
    expect(queue.current!.id, '2');
  });
}
