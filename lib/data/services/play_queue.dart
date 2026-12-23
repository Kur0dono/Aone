import 'dart:math';

import '../models/song.dart';

enum QueueRepeat { off, all, one }

/// The songs to play and the order to play them in.
class PlayQueue {
  PlayQueue({Random? random}) : _random = random ?? Random();

  final Random _random;
  final List<Song> _songs = [];
  List<int> _order = [];
  int _position = 0;
  bool shuffle = false;
  QueueRepeat repeat = QueueRepeat.off;

  Song? get current => _order.isEmpty ? null : _songs[_order[_position]];

  List<Song> get upNext => [
    for (final i in _order.skip(_position + 1)) _songs[i],
  ];

  void start(List<Song> songs, [int index = 0]) {
    _songs
      ..clear()
      ..addAll(songs);
    _reorder(index);
  }

  void add(Song song) {
    _songs.add(song);
    _order.add(_songs.length - 1);
  }

  /// Removes the song at [index] of [upNext].
  void removeUpNext(int index) {
    final removed = _order.removeAt(_position + 1 + index);
    _songs.removeAt(removed);
    // Songs after the removed one have shifted down by one.
    _order = [for (final i in _order) i > removed ? i - 1 : i];
  }

  /// Moves a song of [upNext] from [from] to [to].
  void moveUpNext(int from, int to) {
    final start = _position + 1;
    if (shuffle) {
      _order.insert(start + to, _order.removeAt(start + from));
    } else {
      // Without shuffle the play order is the song list, so move the song itself.
      _songs.insert(start + to, _songs.removeAt(start + from));
    }
  }

  /// Makes the song at [index] of [upNext] the current one.
  void jumpTo(int index) {
    _position += index + 1;
  }

  void toggleShuffle() {
    final playing = _order.isEmpty ? 0 : _order[_position];
    shuffle = !shuffle;
    _reorder(playing);
  }

  void cycleRepeat() {
    repeat = QueueRepeat.values[(repeat.index + 1) % QueueRepeat.values.length];
  }

  /// Moves forward. False if there is nothing next.
  bool next() {
    if (_position < _order.length - 1) {
      _position++;
      return true;
    }
    if (repeat == QueueRepeat.all && _order.isNotEmpty) {
      _position = 0;
      return true;
    }
    return false;
  }

  /// Moves back. False if there is nothing before.
  bool previous() {
    if (_position > 0) {
      _position--;
      return true;
    }
    if (repeat == QueueRepeat.all && _order.isNotEmpty) {
      _position = _order.length - 1;
      return true;
    }
    return false;
  }

  /// Rebuilds the play order, keeping the song at [index] as the current one.
  void _reorder(int index) {
    _order = List.generate(_songs.length, (i) => i);
    if (shuffle && _order.isNotEmpty) {
      _order
        ..removeAt(index)
        ..shuffle(_random)
        ..insert(0, index);
      _position = 0;
    } else {
      _position = _songs.isEmpty ? 0 : index;
    }
  }
}
