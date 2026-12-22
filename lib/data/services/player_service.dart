import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../models/song.dart';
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
  if (youtubeId == null) throw StateError('No YouTube id for song ${song.id}');
  final stream = await yt.resolve(youtubeId);
  return AudioSource.uri(
    Uri.parse(stream.url),
    headers: stream.headers,
    tag: item,
  );
}

/// Plays one song at a time (#10). The queue comes next.
class PlayerService {
  PlayerService(this._yt);

  final YtDlpService _yt;

  // false: Android sends the YouTube headers itself, with no local proxy.
  final _player = AudioPlayer(useProxyForRequestHeaders: false);
  int _request = 0;

  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;

  Future<void> play(Song song) async {
    final request = ++_request;
    await _player.pause();
    final source = await audioSourceFor(song, _yt);
    if (request != _request) {
      return; // another song was tapped while this one loaded
    }
    await _player.setAudioSource(source);
    if (request != _request) return;
    // Not awaited: this future only completes when playback pauses or ends.
    _player.play();
  }

  Future<void> pause() => _player.pause();

  Future<void> resume() async {
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    _player.play();
  }

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> dispose() => _player.dispose();
}

final playerServiceProvider = Provider((ref) {
  final service = PlayerService(ref.watch(ytDlpServiceProvider));
  ref.onDispose(service.dispose);
  return service;
});
