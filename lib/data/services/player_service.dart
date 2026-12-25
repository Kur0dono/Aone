import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../models/song.dart';
import '../repositories/song_repository.dart';
import 'play_queue.dart';
import 'yt_dlp_service.dart';

/// Turns a [Song] into something just_audio can play.
///
/// A file on the phone (phone song or download) is used first. A YouTube song without one
/// gets a fresh link here, right before playing, because links expire.
Future<UriAudioSource> audioSourceFor(Song song, YtDlpService yt) async {
  final thumbnail = song.thumbnail;
  // Shown in the notification and on the lock screen.
  final item = MediaItem(
    id: song.id,
    title: song.title,
    artist: song.artist,
    duration: song.duration,
    artUri: thumbnail == null ? null : Uri.parse(thumbnail),
  );

  final downloaded = song.downloadedPath;
  if (downloaded != null && downloaded.isNotEmpty) {
    return AudioSource.uri(Uri.file(downloaded), tag: item);
  }

  if (song.source == SongSource.local) {
    final content = song.contentUri;
    if (content != null && content.isNotEmpty) {
      return AudioSource.uri(Uri.parse(content), tag: item);
    }
    final path = song.path;
    if (path != null && path.isNotEmpty) {
      return AudioSource.uri(Uri.file(path), tag: item);
    }
    throw StateError('No file for song ${song.id}');
  }

  final youtubeId = song.youtubeId;
  if (youtubeId == null) {
    throw StateError('No YouTube id for song ${song.id}');
  }
  final stream = await yt.resolve(youtubeId);
  return AudioSource.uri(
    Uri.parse(stream.url),
    headers: stream.headers,
    tag: item,
  );
}

/// Plays the songs in the queue, one at a time (#10).
class PlayerService {
  PlayerService(this._yt, this._songs) {
    _completed = _player.processingStateStream
        .where((state) => state == ProcessingState.completed)
        .listen((_) => _onSongEnd());
    _playbackErrors = _player.errorStream.listen((_) => _onPlaybackError());
  }

  final YtDlpService _yt;
  final SongRepository _songs;
  final queue = PlayQueue();

  // false: Android sends the YouTube headers itself, with no local proxy.
  final _player = AudioPlayer(useProxyForRequestHeaders: false);
  final _errors = StreamController<String>.broadcast();
  final _changes = StreamController<void>.broadcast();
  late final StreamSubscription<ProcessingState> _completed;
  late final StreamSubscription<PlayerException> _playbackErrors;
  int _request = 0;
  bool _loading = false;
  bool _fetching = false;

  /// Songs that failed since one last loaded, so skipping can't loop forever.
  final _failed = <String>{};

  /// Every song put in this queue, so Autoplay doesn't repeat them.
  final _queued = <String>{};

  /// The song that already got its one retry.
  String? _retried;

  bool autoplay = true;

  /// Finds songs like the given one, for Autoplay.
  Future<List<Song>> Function(Song song)? similarSongs;

  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;

  /// Fires when the current song or the queue changes. Read [queue] for the new values.
  Stream<void> get changes => _changes.stream;

  /// Messages for the screens to show when a song won't play.
  Stream<String> get errorStream => _errors.stream;

  Future<void> play(Song song) => playQueue([song]);

  Future<void> playQueue(List<Song> songs, [int start = 0]) async {
    _failed.clear();
    _retried = null;
    _queued
      ..clear()
      ..addAll(songs.map((song) => song.id));
    queue.start(songs, start);
    await _loadCurrent();
  }

  void addToQueue(Song song) {
    _queued.add(song.id);
    queue.add(song);
    _changes.add(null);
  }

  void removeFromQueue(int index) {
    queue.removeUpNext(index);
    _changes.add(null);
  }

  void moveInQueue(int from, int to) {
    queue.moveUpNext(from, to);
    _changes.add(null);
  }

  Future<void> jumpTo(int index) async {
    _failed.clear();
    queue.jumpTo(index);
    await _loadCurrent();
  }

  void toggleShuffle() {
    queue.toggleShuffle();
    _changes.add(null);
  }

  void cycleRepeat() {
    queue.cycleRepeat();
    _changes.add(null);
  }

  Future<void> next() async {
    _failed.clear();
    await _advance();
  }

  /// Restarts the song if it's past 3 seconds, otherwise goes back one.
  Future<void> previous() async {
    _failed.clear();
    if (_player.position > const Duration(seconds: 3) || !queue.previous()) {
      await _player.seek(Duration.zero);
    } else {
      await _loadCurrent();
    }
  }

  Future<void> pause() => _player.pause();

  Future<void> resume() async {
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    _player.play();
  }

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> dispose() async {
    await _completed.cancel();
    await _playbackErrors.cancel();
    await _errors.close();
    await _changes.close();
    await _player.dispose();
  }

  /// Plays the next song, asking Autoplay for more at the end. False if there is none.
  Future<bool> _advance() async {
    if (queue.next() || (await _addSimilar() && queue.next())) {
      await _loadCurrent();
      return true;
    }
    return false;
  }

  Future<bool> _addSimilar() async {
    final song = queue.current;
    final find = similarSongs;
    if (!autoplay || find == null || song == null || _fetching) {
      return false;
    }
    final request = _request;
    _fetching = true;
    try {
      final found = await find(song);
      if (request != _request) {
        return false; // another song was chosen while searching
      }
      var added = false;
      for (final similar in found) {
        if (_queued.add(similar.id)) {
          queue.add(similar);
          added = true;
        }
      }
      return added;
    } catch (_) {
      return false;
    } finally {
      _fetching = false;
    }
  }

  Future<void> _onSongEnd() async {
    if (queue.repeat == QueueRepeat.one) {
      await _player.seek(Duration.zero);
    } else if (!await _advance()) {
      await _player.pause();
    }
  }

  /// A song broke while playing, often because its YouTube link expired.
  Future<void> _onPlaybackError() async {
    final song = queue.current;
    if (_loading || song == null) {
      return; // errors while loading are handled in _loadCurrent
    }
    if (song.source == SongSource.youtube && _retried != song.id) {
      _retried = song.id;
      await _loadCurrent(from: _player.position);
    } else {
      await _skipFailed(song);
    }
  }

  Future<void> _skipFailed(Song song) async {
    _errors.add('Couldn\'t play "${song.title}"');
    _failed.add(song.id);
    if (queue.next() && !_failed.contains(queue.current!.id)) {
      await _loadCurrent();
    } else {
      await _player.pause();
    }
  }

  Future<void> _loadCurrent({Duration? from}) async {
    final song = queue.current;
    if (song == null) {
      return;
    }
    final request = ++_request;
    _loading = true;
    _changes.add(null);
    try {
      await _player.pause();
      final source = await audioSourceFor(song, _yt);
      if (request != _request) {
        return; // another song was chosen while this one loaded
      }
      await _player.setAudioSource(source, initialPosition: from);
      if (request != _request) {
        return;
      }
      _loading = false;
      _failed.clear();
      // Not awaited: this future only completes when playback pauses or ends.
      _player.play();
      if (from == null) {
        await _saveToHistory(song);
      }
    } catch (_) {
      if (request != _request) {
        return;
      }
      _loading = false;
      await _skipFailed(song);
    }
  }

  Future<void> _saveToHistory(Song song) async {
    try {
      // Only add the song if it's new, so a saved like or play count isn't overwritten.
      if (await _songs.getSongById(song.id) == null) {
        await _songs.upsertSong(song);
      }
      await _songs.recordPlay(song.id);
    } catch (_) {
      // History failing must not stop the music.
    }
  }
}

/// The song the mini player shows. Null until something plays.
class NowPlaying extends Notifier<Song?> {
  @override
  Song? build() => null;

  void show(Song? song) => state = song;
}

final nowPlayingProvider = NotifierProvider<NowPlaying, Song?>(NowPlaying.new);

final playerServiceProvider = Provider((ref) {
  final yt = ref.watch(ytDlpServiceProvider);
  final service = PlayerService(yt, ref.watch(songRepositoryProvider));
  // Autoplay: when the queue ends, add YouTube songs like the last one.
  service.similarSongs = (song) async {
    final id = song.youtubeId;
    if (id == null) {
      return [];
    }
    return [for (final track in await yt.related(id)) Song.fromYtTrack(track)];
  };
  final nowPlaying = ref.read(nowPlayingProvider.notifier);
  final changes = service.changes.listen(
    (_) => nowPlaying.show(service.queue.current),
  );
  ref.onDispose(changes.cancel);
  ref.onDispose(service.dispose);
  return service;
});
