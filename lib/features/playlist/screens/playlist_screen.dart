import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/page_glow.dart';
import '../../../core/widgets/song_row.dart';
import '../../../data/models/playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../data/services/player_service.dart';
import '../../library/widgets/library_cards.dart';
import '../widgets/edit_playlist_sheet.dart';

/// Full-screen detail page for a single playlist.
///
/// Supports playing all songs, shuffling, editing name/description, and deleting
/// with confirmation.
class PlaylistScreen extends ConsumerWidget {
  const PlaylistScreen({
    super.key,
    required this.playlistId,
    this.onPlayQueue,
    this.onAddSongs,
    this.onSongMore,
    this.onDeleted,
  });

  final String playlistId;
  final void Function(List<Song> songs, int startIndex)? onPlayQueue;
  final VoidCallback? onAddSongs;
  final ValueChanged<Song>? onSongMore;
  final VoidCallback? onDeleted;

  void _playAll(WidgetRef ref, List<Song> songs, [int startIndex = 0]) {
    if (songs.isEmpty) return;
    if (onPlayQueue != null) {
      onPlayQueue!(songs, startIndex);
      return;
    }
    ref.read(playerServiceProvider).playQueue(songs, startIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsProvider);
    final songsAsync = ref.watch(playlistSongsProvider(playlistId));
    final text = Theme.of(context).textTheme;

    final playlists = playlistsAsync.value ?? const <Playlist>[];
    final playlist = playlists.where((p) => p.id == playlistId).firstOrNull;
    final songs = songsAsync.value ?? const <Song>[];

    if (playlist == null) {
      return Stack(
        children: [
          const PageGlow(),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text('Playlist not found'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final totalDuration = songs.fold<Duration>(
      Duration.zero,
      (sum, s) => sum + s.duration,
    );
    final firstArt = songs.isEmpty ? null : songs.first.thumbnail;

    return Stack(
      children: [
        const PageGlow(),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: LibraryArtwork(url: firstArt, size: 200),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          playlist.title,
                          style: text.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                        if (playlist.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            playlist.description,
                            style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                            textAlign: TextAlign.center,
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          'Curated by You • ${tracksLabel(songs.length)} • ${formatDuration(totalDuration)}',
                          style: text.labelSmall!.copyWith(color: AoneColors.faint),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            LibraryPillButton(
                              label: 'Play',
                              icon: Icons.play_arrow_rounded,
                              onPressed: () => _playAll(ref, songs),
                            ),
                            const SizedBox(width: 10),
                            _CircleAction(
                              icon: Icons.shuffle_rounded,
                              tooltip: 'Shuffle play',
                              onPressed: songs.isEmpty
                                  ? null
                                  : () {
                                      final shuffled = [...songs]..shuffle();
                                      _playAll(ref, shuffled);
                                    },
                            ),
                            const SizedBox(width: 10),
                            _CircleAction(
                              icon: Icons.add_rounded,
                              tooltip: 'Add songs',
                              onPressed: onAddSongs,
                            ),
                            const SizedBox(width: 10),
                            _CircleAction(
                              icon: Icons.edit_rounded,
                              tooltip: 'Edit details',
                              onPressed: () => EditPlaylistSheet.show(
                                context,
                                title: playlist.title,
                                description: playlist.description,
                                onSave: (title, description) async {
                                  await ref.read(playlistsProvider.notifier).rename(
                                        playlist,
                                        title: title,
                                        description: description,
                                      );
                                },
                                onDelete: () async {
                                  await ref.read(playlistsProvider.notifier).delete(playlist.id);
                                  if (!context.mounted) return;
                                  if (onDeleted != null) {
                                    onDeleted!();
                                  } else {
                                    Navigator.of(context).pop();
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text('Tracks  ${songs.length}', style: text.titleMedium),
                ),
                Expanded(
                  child: songs.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'No songs in this playlist yet',
                                  style: text.titleMedium,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Add songs from your library or search to start listening.',
                                  style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: songs.length,
                          itemBuilder: (context, index) {
                            final song = songs[index];
                            return SongRow(
                              title: song.title,
                              artist: song.artist,
                              artUrl: song.thumbnail,
                              duration: song.duration,
                              codec: song.codec,
                              bitrateKbps: song.bitrate,
                              sizeBytes: song.size,
                              onTap: () => _playAll(ref, songs, index),
                              onMore: onSongMore == null ? null : () => onSongMore!(song),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AoneColors.raised,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.white),
      ),
    );
  }
}
