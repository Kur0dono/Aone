import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/yt_track.dart';

/// Searches YouTube and gets playable audio links with yt-dlp, which runs inside the app
/// (android/app/src/main/python/aone.py, called through android/.../YtDlpChannel.kt).
///
/// Failures throw a [PlatformException] with code 'YTDLP' and yt-dlp's message.
class YtDlpService {
  static const _channel = MethodChannel('aone/ytdlp');

  /// The link found by [lookUp], waiting for the next [resolve] of the same song.
  ({YtStream stream, DateTime at})? _kept;

  /// The yt-dlp version inside the app.
  Future<String> version() async => (await _channel.invokeMethod<String>('version'))!;

  /// Top YouTube results for [query].
  Future<List<YtTrack>> search(String query, {int limit = 10}) => _tracks('search', {'query': query, 'limit': limit});

  /// Songs like the video [id], from YouTube's Mix, without that video itself. Used by Autoplay.
  Future<List<YtTrack>> related(String id, {int limit = 15}) => _tracks('related', {'id': id, 'limit': limit});

  Future<List<YtTrack>> _tracks(String method, Map<String, Object?> arguments) async {
    final json = await _channel.invokeMethod<String>(method, arguments);
    return [
      for (final e in jsonDecode(json!) as List) YtTrack.fromJson(e as Map<String, dynamic>),
    ];
  }

  /// A direct audio link for the video [id]. [format] is a yt-dlp format string (null = best m4a).
  Future<YtStream> resolve(String id, {String? format}) async {
    final kept = _kept;
    if (kept != null && kept.stream.track.id == id && format == null) {
      _kept = null; // used once: if this link turns out broken, asking again must get a new one
      if (DateTime.now().difference(kept.at) < const Duration(hours: 5)) return kept.stream; // links last ~6 hours
    }
    final json = await _channel.invokeMethod<String>('resolve', {'id': id, 'format': format});
    return YtStream.fromJson(jsonDecode(json!) as Map<String, dynamic>);
  }

  /// Like [resolve], but keeps the link for the next [resolve] of the same song.
  /// The link card uses it, so pressing Play doesn't ask YouTube a second time.
  Future<YtStream> lookUp(String id) async {
    _kept = null;
    final stream = await resolve(id);
    _kept = (stream: stream, at: DateTime.now());
    return stream;
  }
}

final ytDlpServiceProvider = Provider((ref) => YtDlpService());
