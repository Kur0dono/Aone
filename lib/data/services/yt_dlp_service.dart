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

  /// The yt-dlp version inside the app.
  Future<String> version() async => (await _channel.invokeMethod<String>('version'))!;

  /// Top YouTube results for [query].
  Future<List<YtTrack>> search(String query, {int limit = 10}) async {
    final json = await _channel.invokeMethod<String>('search', {'query': query, 'limit': limit});
    return [
      for (final e in jsonDecode(json!) as List) YtTrack.fromJson(e as Map<String, dynamic>),
    ];
  }

  /// A direct audio link for the video [id]. [format] is a yt-dlp format string (null = best m4a).
  Future<YtStream> resolve(String id, {String? format}) async {
    final json = await _channel.invokeMethod<String>('resolve', {'id': id, 'format': format});
    return YtStream.fromJson(jsonDecode(json!) as Map<String, dynamic>);
  }
}

final ytDlpServiceProvider = Provider((ref) => YtDlpService());
