import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/download_button.dart';
import '../../../core/widgets/selection.dart';
import '../../../core/widgets/song_row.dart';
import '../../../data/models/song.dart';
import '../../../data/services/download_service.dart';
import '../../../data/services/player_service.dart';
import '../providers/library_provider.dart';
import 'library_cards.dart';

const _danger = Color(0xFFFF8A80);

/// Ids of the songs picked in the Downloaded tab. The app shell reads it so Back ends the selection first.
class DownloadSelection extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void toggle(String id) => state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
  void set(Iterable<String> ids) => state = ids.toSet();
  void clear() => state = const {};
}

final downloadSelectionProvider = NotifierProvider.autoDispose<DownloadSelection, Set<String>>(DownloadSelection.new);

/// "Downloaded" tab inside the Library screen (#4): storage card, then the downloaded songs.
/// Tap plays the list from that song; long-press selects several to queue or remove.
class DownloadedTab extends ConsumerStatefulWidget {
  const DownloadedTab({super.key, this.onSongMore});

  /// Opens the song options sheet. Null hides the ⋮ button.
  final ValueChanged<Song>? onSongMore;

  @override
  ConsumerState<DownloadedTab> createState() => _DownloadedTabState();
}

class _DownloadedTabState extends ConsumerState<DownloadedTab> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(
      downloadedSongsProvider,
      (_, songs) => ref.read(downloadsProvider.notifier).forgetMissing(songs.value ?? const []),
      fireImmediately: true,
    );
  }

  void _queue(List<Song> songs) {
    final player = ref.read(playerServiceProvider);
    if (player.queue.current == null) {
      player.playQueue(songs); // nothing is playing yet, so start
    } else {
      songs.forEach(player.addToQueue);
    }
    ref.read(downloadSelectionProvider.notifier).clear();
  }

  Future<void> _confirmRemove(List<Song> songs) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AoneColors.card,
        title: Text('Remove ${tracksLabel(songs.length)}?'),
        content: Text(
          'The downloaded files are deleted. The songs stay in your library and playlists, and play online.',
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AoneColors.dim),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: AoneColors.dim)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove', style: TextStyle(color: _danger)),
          ),
        ],
      ),
    );
    if (remove != true || !mounted) return;
    ref.read(downloadSelectionProvider.notifier).clear();
    await ref.read(downloadsProvider.notifier).remove(songs);
  }

  @override
  Widget build(BuildContext context) {
    final songs = ref.watch(downloadedSongsProvider).value ?? const <Song>[];
    final storage = ref.watch(storageProvider).value;
    final selectedIds = ref.watch(downloadSelectionProvider);
    final selection = ref.read(downloadSelectionProvider.notifier);
    final picked = songs.where((song) => selectedIds.contains(song.id)).toList();
    final selecting = picked.isNotEmpty;
    final text = Theme.of(context).textTheme;

    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        ListView.builder(
          padding: EdgeInsets.only(bottom: selecting ? 88 : 0),
          itemCount: songs.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (storage != null) _StorageCard(songs, storage),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${songs.length} Downloaded ${songs.length == 1 ? 'Track' : 'Tracks'}',
                          style: text.titleMedium,
                        ),
                        Text('OFFLINE READY', style: text.labelSmall!.copyWith(color: AoneColors.dim)),
                      ],
                    ),
                  ),
                  if (songs.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        'Songs you download from Search show up here and play without internet.',
                        style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                      ),
                    ),
                ],
              );
            }
            final song = songs[index - 1];
            void toggle() => selection.toggle(song.id);
            return SelectableRow(
              selecting: selecting,
              selected: selectedIds.contains(song.id),
              onToggle: toggle,
              child: SongRow(
                title: song.title,
                artist: song.artist,
                artUrl: song.thumbnail,
                duration: song.duration,
                codec: song.codec,
                bitrateKbps: song.bitrate,
                sizeBytes: song.size,
                onTap: selecting ? toggle : () => ref.read(playerServiceProvider).playQueue(songs, index - 1),
                onLongPress: toggle,
                onMore: selecting || widget.onSongMore == null ? null : () => widget.onSongMore!(song),
              ),
            );
          },
        ),
        if (selecting)
          // onAddToPlaylist is left out until the Add to playlist sheet exists (#18)
          SelectionBar(
            count: picked.length,
            total: songs.length,
            onCancel: selection.clear,
            onAll: (all) => all ? selection.set(songs.map((song) => song.id)) : selection.clear(),
            onQueue: () => _queue(picked),
            extra: IconButton(
              onPressed: () => _confirmRemove(picked),
              tooltip: 'Remove downloads',
              icon: const Icon(Icons.delete_outline_rounded, color: _danger),
            ),
          ),
      ],
    );
  }
}

/// How full the phone is, how much of it is downloads, and a way to free space.
class _StorageCard extends ConsumerWidget {
  const _StorageCard(this.songs, this.storage);
  final List<Song> songs;
  final StorageInfo storage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final small = text.labelSmall!.copyWith(color: AoneColors.dim);
    final downloads = formatSize(songs.fold(0, (sum, song) => sum + (song.size ?? 0)));
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AoneColors.card, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storage_rounded, size: 20, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Offline Cache & Storage', style: text.labelLarge),
                    Text(
                      '${formatSize(storage.total - storage.free)} of ${formatSize(storage.total)} used • '
                      '${tracksLabel(songs.length)} ($downloads)',
                      style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          StorageBar(storage, color: Colors.white),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Music downloads ($downloads)', style: small),
              Text('${formatSize(storage.free)} free', style: small),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: ref.read(downloadServiceProvider).openStorageSettings,
            style: FilledButton.styleFrom(backgroundColor: AoneColors.raised, foregroundColor: AoneColors.text),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [Icon(Icons.cleaning_services_rounded, size: 16), Text('Manage Storage')],
            ),
          ),
        ],
      ),
    );
  }
}
