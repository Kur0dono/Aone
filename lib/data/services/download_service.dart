import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';
import '../repositories/playlist_repository.dart';
import '../repositories/song_repository.dart';
import 'phone_songs_service.dart';

/// A finished download, with the file's real format.
typedef DownloadedFile = ({String path, String? codec, int? bitrateKbps, int sizeBytes});

/// Space on the phone, in bytes.
typedef StorageInfo = ({int free, int total});

/// Downloads songs with yt-dlp (android/.../DownloadChannel.kt) and looks after the files.
class DownloadService {
  DownloadService() {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'progress') return;
      final args = call.arguments as Map;
      final total = args['total'] as int;
      _progress[args['id']]?.call(total > 0 ? (args['done'] as int) / total : null);
    });
  }

  static const _channel = MethodChannel('aone/downloads');
  final _progress = <String, void Function(double? progress)>{};

  /// The app's own music folder: needs no permission, and the phone-songs scan doesn't pick it up.
  Future<String> _dir() async {
    final external = await getExternalStorageDirectories(type: StorageDirectory.music);
    if (external != null && external.isNotEmpty) return external.first.path;
    final dir = Directory(p.join((await getApplicationSupportDirectory()).path, 'music'));
    return (await dir.create(recursive: true)).path;
  }

  /// Saves the audio of the video [videoId]. [onProgress] gets 0 to 1, or null while the size isn't known.
  /// Failures throw a [PlatformException] with code 'YTDLP' and yt-dlp's message.
  Future<DownloadedFile> download(String videoId, void Function(double? progress) onProgress) async {
    _progress[videoId] = onProgress;
    try {
      final json = await _channel.invokeMethod<String>('download', {'id': videoId, 'dir': await _dir()});
      final file = jsonDecode(json!) as Map<String, dynamic>;
      return (
        path: file['path'] as String,
        codec: file['acodec'] as String?,
        bitrateKbps: file['abr'] as int?,
        sizeBytes: file['size'] as int,
      );
    } finally {
      _progress.remove(videoId);
    }
  }

  Future<StorageInfo> storage() async {
    final disk = await _channel.invokeMapMethod<String, int>('storage', {'dir': await _dir()});
    return (free: disk!['free']!, total: disk['total']!);
  }

  Future<void> openStorageSettings() => _channel.invokeMethod('openStorageSettings');

  /// Deletes a downloaded file. Never touches anything outside our own folder.
  Future<void> delete(String path) async {
    if (!p.isWithin(await _dir(), path)) return;
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  /// Whether a downloaded file was deleted outside the app.
  bool isGone(String path) => isLocalFileGone(path);
}

final downloadServiceProvider = Provider((ref) => DownloadService());

/// Space on the phone, read again whenever the saved songs change.
final storageProvider = FutureProvider.autoDispose<StorageInfo>((ref) {
  ref.watch(songsProvider);
  return ref.watch(downloadServiceProvider).storage();
});

/// Bytes [song] needs: its real size when known, otherwise a guess from its length (~130 kbps AAC).
int estimateBytes(Song song) => song.size ?? song.duration.inSeconds * 16500;

/// Keeps 50 MB free, because a completely full phone misbehaves.
bool hasSpaceFor(int freeBytes, int neededBytes) => freeBytes > neededBytes + 50000000;

sealed class DownloadState {
  const DownloadState();
}

class NotDownloaded extends DownloadState {
  const NotDownloaded();
}

class Downloading extends DownloadState {
  const Downloading([this.progress]);

  /// 0 to 1, or null while the size isn't known yet.
  final double? progress;
}

class Downloaded extends DownloadState {
  const Downloaded();
}

class DownloadFailed extends DownloadState {
  const DownloadFailed();
}

/// Downloads started since the app opened, by YouTube id. Older ones are only in the database.
class DownloadsNotifier extends Notifier<Map<String, DownloadState>> {
  @override
  Map<String, DownloadState> build() => const {};

  /// Downloads [song] and saves it to the library. Check the free space first (see startDownload).
  Future<void> start(Song song) async {
    final id = song.youtubeId!;
    if (state[id] is Downloading) return;
    state = {...state, id: const Downloading()};
    try {
      final file = await ref
          .read(downloadServiceProvider)
          .download(id, (progress) => state = {...state, id: Downloading(progress)});
      final songs = ref.read(songRepositoryProvider);
      await songs.upsertSong(song.copyWith(codec: file.codec, bitrate: file.bitrateKbps, size: file.sizeBytes));
      await songs.updateDownloadedPath(song.id, file.path);
      _refresh();
      state = {...state, id: const Downloaded()};
    } catch (_) {
      state = {...state, id: const DownloadFailed()};
    }
  }

  /// Deletes the downloaded files. The songs stay in the library and playlists, and play online.
  Future<void> remove(List<Song> songs) async {
    for (final song in songs) {
      await ref.read(downloadServiceProvider).delete(song.downloadedPath!);
    }
    await _unlist(songs);
  }

  /// Stops listing downloads whose file was deleted outside the app (e.g. with a file manager).
  Future<void> forgetMissing(List<Song> songs) async {
    final service = ref.read(downloadServiceProvider);
    final gone = songs.where((song) => service.isGone(song.downloadedPath!)).toList();
    if (gone.isNotEmpty) await _unlist(gone);
  }

  Future<void> _unlist(List<Song> songs) async {
    for (final song in songs) {
      await ref.read(songRepositoryProvider).updateDownloadedPath(song.id, null);
    }
    state = {...state}..removeWhere((id, _) => songs.any((song) => song.youtubeId == id));
    _refresh();
  }

  void _refresh() {
    ref.invalidate(songsProvider);
    ref.invalidate(likedSongsProvider);
    ref.invalidate(playlistSongsProvider);
  }
}

final downloadsProvider = NotifierProvider<DownloadsNotifier, Map<String, DownloadState>>(DownloadsNotifier.new);

/// What the download button of one YouTube song shows.
final downloadStateProvider = Provider.family<DownloadState, String>((ref, youtubeId) {
  final recent = ref.watch(downloadsProvider.select((downloads) => downloads[youtubeId]));
  if (recent != null) return recent;
  final saved = ref.watch(
    songsProvider.select(
      (songs) => songs.value?.any((song) => song.youtubeId == youtubeId && song.isAvailableOffline) ?? false,
    ),
  );
  return saved ? const Downloaded() : const NotDownloaded();
});
