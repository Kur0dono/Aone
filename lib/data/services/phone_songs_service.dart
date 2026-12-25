import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:on_audio_query_pluse/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/song.dart';

/// Minimum track length kept when scanning the phone (skips ringtones and short clips).
const int kMinLocalSongDurationMs = 30000;

/// Maps an audio file extension to a display codec label.
String? codecFromExtension(String? ext) {
  return switch (ext?.toLowerCase().replaceAll('.', '')) {
    'flac' => 'FLAC',
    'mp3' => 'MP3',
    'm4a' || 'aac' => 'AAC',
    'ogg' || 'opus' => 'OPUS',
    'wav' => 'WAV',
    _ => null,
  };
}

/// Returns true only when [path] is missing while its storage volume is mounted.
///
/// If a file sits on an unmounted SD card (its parent/volume root does not exist),
/// this returns false so a temporarily removed card does not wipe songs or playlists.
bool isLocalFileGone(String path) {
  final file = File(path);
  if (file.existsSync()) return false;

  // On Android storage paths like /storage/emulated/0/... or /storage/XXXX-XXXX/...,
  // check that the volume root still exists before treating the file as deleted.
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();
  if (segments.length >= 2 && segments[0] == 'storage') {
    final volumeRoot = segments[1] == 'emulated' && segments.length >= 3
        ? '/storage/emulated/${segments[2]}'
        : '/storage/${segments[1]}';
    if (!Directory(volumeRoot).existsSync()) return false;
  } else if (!file.parent.existsSync()) {
    return false;
  }
  return true;
}

/// Service that checks audio permission and scans songs stored on the phone.
abstract interface class PhoneSongsService {
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<List<Song>> querySongs();
  bool isFileGone(String path);
}

/// Android implementation backed by `permission_handler` and `on_audio_query_pluse`.
class DevicePhoneSongsService implements PhoneSongsService {
  DevicePhoneSongsService({OnAudioQuery? audioQuery}) : _audioQuery = audioQuery ?? OnAudioQuery();

  final OnAudioQuery _audioQuery;

  @override
  Future<bool> hasPermission() async {
    final audioGranted = await Permission.audio.isGranted;
    if (audioGranted) return true;
    return Permission.storage.isGranted;
  }

  @override
  Future<bool> requestPermission() async {
    final audioStatus = await Permission.audio.request();
    if (audioStatus.isGranted) return true;
    final storageStatus = await Permission.storage.request();
    return storageStatus.isGranted;
  }

  @override
  Future<List<Song>> querySongs() async {
    final granted = await hasPermission();
    if (!granted) return const [];

    final models = await _audioQuery.querySongs(
      sortType: SongSortType.DATE_ADDED,
      orderType: OrderType.DESC_OR_GREATER,
      uriType: UriType.EXTERNAL,
      ignoreCase: true,
    );

    final songs = <Song>[];
    for (final m in models) {
      final durationMs = m.duration ?? 0;
      if (durationMs < kMinLocalSongDurationMs) continue;

      final artist = (m.artist == null || m.artist!.trim().isEmpty || m.artist == '<unknown>')
          ? 'Unknown artist'
          : m.artist!.trim();
      final title = m.title.trim().isEmpty ? m.displayNameWOExt : m.title.trim();

      songs.add(
        Song(
          id: 'local_${m.id}',
          source: SongSource.local,
          path: m.data,
          contentUri: m.uri,
          title: title,
          artist: artist,
          duration: Duration(milliseconds: durationMs),
          codec: codecFromExtension(m.fileExtension),
          size: m.size > 0 ? m.size : null,
          addedAt: m.dateAdded == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(m.dateAdded! * 1000),
        ),
      );
    }
    return songs;
  }

  @override
  bool isFileGone(String path) => isLocalFileGone(path);
}

final phoneSongsServiceProvider = Provider<PhoneSongsService>((ref) {
  return DevicePhoneSongsService();
});
