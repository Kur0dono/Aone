import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/yt_track.dart';
import '../../../data/services/yt_dlp_service.dart';

/// The Search tab's results. `null` means nothing has been searched yet.
class SearchNotifier extends AsyncNotifier<List<YtTrack>?> {
  String _query = '';
  int _run = 0;

  @override
  // Not async: starts as 'nothing searched' at once, instead of a moment of 'loading'.
  FutureOr<List<YtTrack>?> build() => null;

  Future<void> search(String text) async {
    _query = text.trim();
    final run = ++_run;
    if (_query.isEmpty) {
      state = const AsyncData(null);
      return;
    }
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() => ref.read(ytDlpServiceProvider).search(_query));
    if (run == _run) state = result; // a newer search started meanwhile: its answer wins
  }

  Future<void> retry() => search(_query);
}

final searchProvider = AsyncNotifierProvider<SearchNotifier, List<YtTrack>?>(SearchNotifier.new);

/// True when YouTube is refusing searches from this network for a while ("confirm you're not a bot").
bool isRateLimited(Object error) =>
    (error is PlatformException ? error.message ?? '' : '$error').contains('not a bot');
