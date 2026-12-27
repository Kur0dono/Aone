import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/song_row.dart';
import '../../../data/models/song.dart';
import '../../../data/services/phone_songs_service.dart';
import '../../../data/services/player_service.dart';
import '../providers/phone_songs_provider.dart';
import 'library_cards.dart';

/// "On my phone" tab inside the Library screen.
///
/// Matches `OnMyPhoneTab.kt`: storage permission dialog, empty state with scan
/// hint, storage summary card, sort menu, and playable local song rows.
class OnMyPhoneTab extends ConsumerStatefulWidget {
  const OnMyPhoneTab({
    super.key,
    this.onSongTap,
    this.onPlayQueue,
    this.onSongMore,
    this.onSearch,
    this.checkOnInit = true,
  });

  final ValueChanged<Song>? onSongTap;
  final void Function(List<Song> songs, int index)? onPlayQueue;
  final ValueChanged<Song>? onSongMore;
  final VoidCallback? onSearch;
  final bool checkOnInit;

  @override
  ConsumerState<OnMyPhoneTab> createState() => _OnMyPhoneTabState();
}

class _OnMyPhoneTabState extends ConsumerState<OnMyPhoneTab> {
  @override
  void initState() {
    super.initState();
    if (widget.checkOnInit) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(phoneSongsProvider.notifier).checkPermission();
      });
    }
  }

  Future<void> _showStorageDialog() async {
    final allow = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AoneColors.card,
        title: const Text('Allow Storage Access'),
        content: Text(
          'Aone reads audio files on this phone to play them. Nothing is uploaded.',
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AoneColors.dim),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now', style: TextStyle(color: AoneColors.dim)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Continue', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (allow == true && mounted) {
      await ref.read(phoneSongsProvider.notifier).requestPermissionAndScan();
    }
  }

  void _playAt(List<Song> songs, int index) {
    final song = songs[index];
    if (widget.onPlayQueue != null) {
      widget.onPlayQueue!(songs, index);
      return;
    }
    if (widget.onSongTap != null) {
      widget.onSongTap!(song);
      return;
    }
    ref.read(playerServiceProvider).playQueue(songs, index);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(phoneSongsProvider);
    final text = Theme.of(context).textTheme;

    if (!state.hasPermission) {
      return _PhoneEmptyView(
        title: 'Let Aone see your music',
        body: 'Allow access to list the songs saved on your phone and SD card.',
        buttonLabel: 'Allow access',
        onButton: _showStorageDialog,
      );
    }

    if (state.songs.isEmpty && !state.scanning) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _PhoneEmptyView(
            title: 'No songs yet, try search',
            body: 'We could not find any compatible audio files on your device or SD card storage.',
            buttonLabel: widget.onSearch != null ? 'Search Music' : 'Scan Device',
            icon: widget.onSearch != null ? Icons.search_rounded : Icons.refresh_rounded,
            onButton: widget.onSearch ?? () => ref.read(phoneSongsProvider.notifier).scan(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AoneColors.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_rounded, color: AoneColors.dim, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Looking for local audio files? Tap Scan Device. Aone checks Music, Download, and Telegram folders (.flac, .mp3, .wav, .m4a).',
                      style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: state.songs.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AoneColors.card,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.smartphone_rounded, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Internal Storage & SD Card', style: text.labelLarge),
                        Text(
                          '${tracksLabel(state.songs.length)} • ${formatSize(state.totalBytes)}',
                          style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                        ),
                      ],
                    ),
                  ),
                  if (state.scanning)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    ),
                ],
              ),
            ),
          );
        }

        if (index == 1) {
          final count = state.songs.length;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Text(
                  count == 1 ? '1 Track' : '$count Tracks',
                  style: text.titleMedium,
                ),
                const Spacer(),
                PopupMenuButton<PhoneSort>(
                  color: AoneColors.raised,
                  initialValue: state.sort,
                  onSelected: (sort) => ref.read(phoneSongsProvider.notifier).setSort(sort),
                  itemBuilder: (context) => [
                    for (final option in PhoneSort.values)
                      PopupMenuItem<PhoneSort>(
                        value: option,
                        child: Text(
                          option.label,
                          style: text.bodyMedium!.copyWith(
                            color: option == state.sort ? Colors.white : AoneColors.dim,
                          ),
                        ),
                      ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AoneColors.card,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.sort.label,
                          style: text.labelMedium!.copyWith(color: AoneColors.text),
                        ),
                        const Icon(Icons.arrow_drop_down_rounded, color: AoneColors.dim, size: 18),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final songIndex = index - 2;
        final song = state.songs[songIndex];
        return SongRow(
          title: song.title,
          artist: song.artist,
          artwork: song.thumbnail == null ? null : _LocalArtwork(uri: song.thumbnail!),
          duration: song.duration,
          codec: song.codec,
          bitrateKbps: song.bitrate,
          sizeBytes: song.size,
          onTap: () => _playAt(state.songs, songIndex),
          onMore: widget.onSongMore == null ? null : () => widget.onSongMore!(song),
        );
      },
    );
  }
}

class _PhoneEmptyView extends StatelessWidget {
  const _PhoneEmptyView({
    required this.title,
    required this.body,
    required this.buttonLabel,
    required this.onButton,
    this.icon,
  });

  final String title;
  final String body;
  final String buttonLabel;
  final VoidCallback onButton;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 32),
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: AoneColors.card,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.phonelink_erase_rounded, color: AoneColors.dim, size: 40),
          ),
          const SizedBox(height: 20),
          Text(title, style: text.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            body,
            style: text.bodyMedium!.copyWith(color: AoneColors.dim),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          LibraryPillButton(label: buttonLabel, icon: icon, onPressed: onButton),
        ],
      ),
    );
  }
}

/// Loads local album art bytes from `PhoneSongsChannel` and caches them in memory.
class _LocalArtwork extends ConsumerStatefulWidget {
  const _LocalArtwork({required this.uri});
  final String uri;

  @override
  ConsumerState<_LocalArtwork> createState() => _LocalArtworkState();
}

class _LocalArtworkState extends ConsumerState<_LocalArtwork> {
  static final Map<String, Future<Uint8List?>> _cache = {};
  late Future<Uint8List?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load(widget.uri);
  }

  @override
  void didUpdateWidget(covariant _LocalArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uri != widget.uri) {
      _future = _load(widget.uri);
    }
  }

  Future<Uint8List?> _load(String uri) {
    return _cache.putIfAbsent(
      uri,
      () => ref.read(phoneSongsServiceProvider).getArtwork(uri),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return const SizedBox.shrink();
        }
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
        );
      },
    );
  }
}
