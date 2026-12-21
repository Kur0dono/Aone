import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/yt_track.dart';
import '../../../data/services/youtube_link.dart';
import '../../../data/services/yt_dlp_service.dart';

/// What the Search tab shows after a search.
sealed class SearchResult {
  const SearchResult();
}

/// Searched by name: the top results.
final class TrackResults extends SearchResult {
  const TrackResults(this.tracks);
  final List<YtTrack> tracks;
}

/// Pasted a video link: that one song, ready to play (the Link Result card).
final class LinkResult extends SearchResult {
  const LinkResult(this.stream);
  final YtStream stream;
}

/// A pasted link we can't look up. Its [message] is shown as is, with no Retry.
class BadLinkException implements Exception {
  const BadLinkException(this.message);
  final String message;
}

/// The Search tab's state. `null` means nothing has been searched yet.
class SearchNotifier extends AsyncNotifier<SearchResult?> {
  String _query = '';
  int _run = 0;

  @override
  // Not async: starts as 'nothing searched' at once, instead of a moment of 'loading'.
  FutureOr<SearchResult?> build() => null;

  /// Searches by name, or looks up the video when [text] is a YouTube link.
  Future<void> search(String text) async {
    _query = text.trim();
    final run = ++_run;
    final link = parseLink(_query);
    if (_query.isEmpty) {
      state = const AsyncData(null);
      return;
    }
    if (link is PlaylistLink || link is OtherLink) {
      state = AsyncError(
        BadLinkException(
          link is PlaylistLink
              ? "Playlist links aren't supported yet, paste a link to one song"
              : "Can't read this link, search by name instead",
        ),
        StackTrace.current,
      );
      return;
    }
    state = const AsyncLoading();
    final yt = ref.read(ytDlpServiceProvider);
    final result = await AsyncValue.guard<SearchResult?>(
      () async => link is VideoLink ? LinkResult(await yt.resolve(link.id)) : TrackResults(await yt.search(_query)),
    );
    if (run == _run) state = result; // a newer search started meanwhile: its answer wins
  }

  Future<void> retry() => search(_query);
}

final searchProvider = AsyncNotifierProvider<SearchNotifier, SearchResult?>(SearchNotifier.new);

/// True when YouTube is refusing searches from this network for a while ("confirm you're not a bot").
bool isRateLimited(Object error) => (error is PlatformException ? error.message ?? '' : '$error').contains('not a bot');
