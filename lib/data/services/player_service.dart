import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../models/song.dart';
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
  PlayerService(this._yt) {
    _completed = _player.processingStateStream
        .where((state) => state == ProcessingState.completed)
        .listen((_) => _onSongEnd());
  }

  final YtDlpService _yt;
  final queue = PlayQueue();

  // false: Android sends the YouTube headers itself, with no local proxy.
  final _player = AudioPlayer(useProxyForRequestHeaders: false);
  late final StreamSubscription<ProcessingState> _completed;
  int _request = 0;

  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;

  Future<void> play(Song song) => playQueue([song]);

  Future<void> playQueue(List<Song> songs, [int start = 0]) async {
    queue.start(songs, start);
    await _loadCurrent();
  }

  void addToQueue(Song song) => queue.add(song);

  void toggleShuffle() => queue.toggleShuffle();

  void cycleRepeat() => queue.cycleRepeat();

  Future<void> next() async {
    if (queue.next()) {
      await _loadCurrent();
    }
  }

  /// Restarts the song if it's past 3 seconds, otherwise goes back one.
  Future<void> previous() async {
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
    await _player.dispose();
  }

  Future<void> _onSongEnd() async {
    if (queue.repeat == QueueRepeat.one) {
      await _player.seek(Duration.zero);
    } else if (queue.next()) {
      await _loadCurrent();
    } else {
      await _player.pause();
    }
  }

  Future<void> _loadCurrent() async {
    final song = queue.current;
    if (song == null) {
      return;
    }
    final request = ++_request;
    await _player.pause();
    final source = await audioSourceFor(song, _yt);
    if (request != _request) {
      return; // another song was chosen while this one loaded
    }
    await _player.setAudioSource(source);
    if (request != _request) {
      return;
    }
    // Not awaited: this future only completes when playback pauses or ends.
    _player.play();
  }
}

final playerServiceProvider = Provider((ref) {
  final service = PlayerService(ref.watch(ytDlpServiceProvider));
  ref.onDispose(service.dispose);
  return service;
});
