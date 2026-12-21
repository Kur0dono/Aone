import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/aone_style.dart';
import '../../../core/widgets/song_row.dart';
import '../../../data/services/youtube_link.dart';
import '../providers/search_provider.dart';
import '../widgets/link_card.dart';
import '../widgets/page_glow.dart';
import '../widgets/search_field.dart';

/// Search tab: search YouTube by song name, or paste a YouTube link. Looks like the Kotlin app's Search screen.
/// Only the page itself: the tab bar and mini player come from the app shell (#6).
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _search(String text) => ref.read(searchProvider.notifier).search(text);

  /// A pasted video link is clear enough to look up at once, without pressing search (as in the Kotlin app).
  void _onChanged(String text) {
    if (parseLink(text) is! VideoLink) return;
    FocusScope.of(context).unfocus();
    _search(text);
  }

  void _clear() {
    _text.clear();
    _search('');
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(searchProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF131313),
      body: Stack(
        children: [
          const PageGlow(),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Text('Search', style: AoneStyle.titleLarge),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SearchField(controller: _text, onSubmitted: _search, onClear: _clear, onChanged: _onChanged),
                ),
                const SizedBox(height: 16),
                Expanded(child: _body(results)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AsyncValue<SearchResult?> results) => switch (results) {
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
        // shortcut: Play waits for the player service (#10), Download for downloads (#4); hook them up here
        LinkCard(stream: stream, onPlay: () {}, onDownload: () {}),
      ],
    ),
    AsyncData(value: TrackResults(:final tracks)) when tracks.isEmpty => const _Hint('No results. Try another name.'),
    AsyncData(value: TrackResults(:final tracks)) => ListView(
      padding: EdgeInsets.zero,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.stars_rounded, size: 18, color: Colors.white),
              SizedBox(width: 8),
              Text('Top Results', style: AoneStyle.titleMedium),
            ],
          ),
        ),
        for (final t in tracks)
          // shortcut: tapping plays nothing until the player service (#10) exists; call it here then
          SongRow(title: t.title, artist: t.artist, artUrl: t.thumbnail, duration: t.duration, onTap: () {}),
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
    child: Text(text, style: AoneStyle.bodyMedium),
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
        Text(message, style: AoneStyle.bodyLarge),
        if (onRetry != null) ...[
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              textStyle: AoneStyle.labelLarge,
            ),
            child: const Text('Retry'),
          ),
        ],
      ],
    ),
  );
}
