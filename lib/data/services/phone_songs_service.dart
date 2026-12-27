import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

/// Converts a map returned by `PhoneSongsChannel.kt` into a [Song].
Song parsePhoneSongMap(Map<Object?, Object?> map) {
  final id = map['id'];
  final path = map['path'] as String?;
  final durationMs = (map['durationMs'] as num?)?.toInt() ?? 0;
  final sizeBytes = (map['sizeBytes'] as num?)?.toInt();
  final addedAtMs = (map['addedAt'] as num?)?.toInt();
  final codec = map['codec'] as String? ??
      (path == null ? null : codecFromExtension(path.split('.').last));

  return Song(
    id: 'local_$id',
    source: SongSource.local,
    path: path,
    contentUri: map['contentUri'] as String?,
    title: (map['title'] as String?) ?? 'Unknown title',
    artist: (map['artist'] as String?) ?? 'Unknown artist',
    duration: Duration(milliseconds: durationMs),
    thumbnail: map['artUri'] as String?,
    codec: codec,
    bitrate: (map['bitrateKbps'] as num?)?.toInt(),
    size: (sizeBytes != null && sizeBytes > 0) ? sizeBytes : null,
    addedAt: addedAtMs == null ? null : DateTime.fromMillisecondsSinceEpoch(addedAtMs),
  );
}

/// Returns true only when [path] is missing while its storage volume is mounted.
///
/// If a file sits on an unmounted SD card (its parent/volume root does not exist),
/// this returns false so a temporarily removed card does not wipe songs or playlists.
bool isLocalFileGone(String path) {
  final file = File(path);
  if (file.existsSync()) return false;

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

  /// Fast read from Android's MediaStore index. Returns null if unreadable.
  Future<List<Song>?> querySongs();

  /// Runs Android's MediaScanner on Music/Download/Telegram folders, then queries.
  /// Returns null if unreadable.
  Future<List<Song>?> scanSongs();

  /// Loads embedded/cached cover art bytes for a local `content://` URI, or null if none.
  Future<Uint8List?> getArtwork(String artUri);

  bool isFileGone(String path);
}

/// Android implementation backed by `permission_handler` and `PhoneSongsChannel.kt`.
class DevicePhoneSongsService implements PhoneSongsService {
  static const MethodChannel _channel = MethodChannel('aone/phone_songs');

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
  Future<List<Song>?> querySongs() => _invokeSongList('query');

  @override
  Future<List<Song>?> scanSongs() => _invokeSongList('scan');

  Future<List<Song>?> _invokeSongList(String method) async {
    final granted = await hasPermission();
    if (!granted) return null;

    final raw = await _channel.invokeListMethod<Map<Object?, Object?>>(method);
    if (raw == null) return null;
    return raw.map(parsePhoneSongMap).toList();
  }

  @override
  Future<Uint8List?> getArtwork(String artUri) async {
    if (artUri.isEmpty) return null;
    try {
      return await _channel.invokeMethod<Uint8List>('artwork', {'uri': artUri});
    } on PlatformException {
      return null;
    }
  }

  @override
  bool isFileGone(String path) => isLocalFileGone(path);
}

final phoneSongsServiceProvider = Provider<PhoneSongsService>((ref) {
  return DevicePhoneSongsService();
});
