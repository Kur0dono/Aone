import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/download_button.dart';
import '../../../core/widgets/page_glow.dart';
import '../../../core/widgets/song_row.dart';
import '../../../data/models/song.dart';
import '../../../data/models/yt_track.dart';
import '../../../data/repositories/song_repository.dart';
import '../../../data/services/download_service.dart';
import '../../../data/services/player_service.dart';
import '../../../data/services/youtube_link.dart';
import '../providers/search_provider.dart';
import '../widgets/link_card.dart';
import '../widgets/search_field.dart';

/// Search tab: search YouTube by song name, or paste a YouTube link.
/// Only the page itself: the tab bar and mini player come from the app shell (#6).
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();
  StreamSubscription<String>? _playerErrors;

  @override
  void dispose() {
    _playerErrors?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _search(String text) => ref.read(searchProvider.notifier).search(text);

  /// A pasted video link is clear enough to look up at once, without pressing search.
  void _onChanged(String text) {
    if (parseLink(text) is! VideoLink) return;
    FocusScope.of(context).unfocus();
    _search(text);
  }

  /// Plays just this song, not the whole result list.
  Future<void> _play(YtTrack track) async {
    final player = ref.read(playerServiceProvider);
    // show the player's message when a song won't play
    _playerErrors ??= player.errorStream.listen((message) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    });
    final song = Song.fromYtTrack(track);
    // the saved copy knows its downloaded file, so a downloaded song doesn't stream
    player.play(await ref.read(songRepositoryProvider).getSongById(song.id) ?? song);
  }

  void _clear() {
    _text.clear();
    _search('');
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(searchProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: Stack(
        children: [
          const PageGlow(),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Text('Search', style: text.titleLarge),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SearchField(controller: _text, onSubmitted: _search, onClear: _clear, onChanged: _onChanged),
                ),
                const SizedBox(height: 16),
                Expanded(child: _body(results, text)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AsyncValue<SearchResult?> results, TextTheme text) => switch (results) {
    AsyncLoading() => const Padding(
      padding: EdgeInsets.all(32),
      child: Align(
        alignment: Alignment.topCenter,
        child: CircularProgressIndicator(color: Colors.white),
      ),
    ),
    AsyncError(error: BadLinkException(:final message)) => _Problem(message),
    AsyncError(:final error) => _Problem(
      isRateLimited(error)
          ? 'YouTube is limiting requests from this network. Try again in a little while.'
          : "Couldn't reach YouTube. Check your connection and try again.",
      onRetry: ref.read(searchProvider.notifier).retry,
    ),
    AsyncData(value: null) => const _Hint('Type a song name, or paste a YouTube link.'),
    AsyncData(value: LinkResult(:final stream)) => ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        LinkCard(
          stream: stream,
          onPlay: () => _play(stream.track),
          download: ref.watch(downloadStateProvider(stream.track.id)),
          onDownload: () =>
              startDownload(context, ref, Song.fromYtTrack(stream.track).copyWith(size: stream.sizeBytes)),
        ),
      ],
    ),
    AsyncData(value: TrackResults(:final tracks)) when tracks.isEmpty => const _Hint('No results. Try another name.'),
    AsyncData(value: TrackResults(:final tracks)) => ListView(
      padding: EdgeInsets.zero,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.stars_rounded, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text('Top Results', style: text.titleMedium),
            ],
          ),
        ),
        for (final t in tracks)
          SongRow(
            title: t.title,
            artist: t.artist,
            artUrl: t.thumbnail,
            duration: t.duration,
            onTap: () => _play(t),
            trailing: DownloadButton(Song.fromYtTrack(t)),
          ),
      ],
    ),
  };
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Text(text, style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AoneColors.dim)),
  );
}

class _Problem extends StatelessWidget {
  const _Problem(this.message, {this.onRetry});
  final String message;

  /// No Retry button when null (e.g. a link we can't read: retrying wouldn't help).
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: Theme.of(context).textTheme.bodyLarge),
        if (onRetry != null) ...[
          const SizedBox(height: 12),
          // white with black text comes from the theme
          FilledButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ],
    ),
  );
}
