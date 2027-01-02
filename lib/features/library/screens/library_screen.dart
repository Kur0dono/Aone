import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glows.dart';
import '../../../core/widgets/song_row.dart';
import '../../../data/models/playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/song_repository.dart';
import '../../playlist/screens/new_playlist_screen.dart';
import '../../playlist/screens/playlist_screen.dart';
import '../providers/library_provider.dart';
import '../providers/phone_songs_provider.dart';
import '../widgets/library_cards.dart';
import '../widgets/on_my_phone_tab.dart';

/// Library tab screen with All, Playlists, Downloaded, and On my phone tabs.
///
/// Matches the Kotlin app's `LibraryScreen.kt` layout and exposes callbacks for
/// screens built in issues #4, #16, #17, and #18.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({
    super.key,
    this.onNewPlaylist,
    this.onPlaylistTap,
    this.onLikedTap,
    this.onSongTap,
    this.onSongMore,
    this.onScanDevice,
    this.scanning = false,
  });

  final VoidCallback? onNewPlaylist;
  final ValueChanged<String>? onPlaylistTap;
  final VoidCallback? onLikedTap;
  final ValueChanged<Song>? onSongTap;
  final ValueChanged<Song>? onSongMore;
  final VoidCallback? onScanDevice;
  final bool scanning;

  void _openNewPlaylist(BuildContext context) {
    if (onNewPlaylist != null) {
      onNewPlaylist!();
      return;
    }
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondaryAnimation) => const NewPlaylistScreen(),
      ),
    );
  }

  void _openPlaylist(BuildContext context, String playlistId) {
    if (onPlaylistTap != null) {
      onPlaylistTap!(playlistId);
      return;
    }
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondaryAnimation) => PlaylistScreen(playlistId: playlistId),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(libraryTabProvider);
    final phoneState = ref.watch(phoneSongsProvider);
    final songs = ref.watch(songsProvider).value ?? const <Song>[];
    final liked = ref.watch(likedSongsProvider).value ?? const <Song>[];
    final downloaded = ref.watch(downloadedSongsProvider).value ?? const <Song>[];
    final local = ref.watch(localSongsProvider).value ?? const <Song>[];
    final playlists = ref.watch(playlistSummariesProvider).value ?? const <PlaylistSummary>[];
    final isScanning = scanning || phoneState.scanning;

    final text = Theme.of(context).textTheme;

    return Glows(
      const [Glow(Color(0x28393939), 240, 40)],
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  Text('Library', style: text.titleLarge),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AoneColors.raised,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${playlists.length + 3}',
                      style: text.labelSmall!.copyWith(color: AoneColors.dim),
                    ),
                  ),
                  const Spacer(),
                  if (tab == LibraryTab.phone)
                    LibraryPillButton(
                      label: isScanning ? 'Scanning...' : 'Scan Device',
                      icon: isScanning ? null : Icons.add_rounded,
                      primary: false,
                      onPressed: onScanDevice ?? () => ref.read(phoneSongsProvider.notifier).scan(),
                    )
                  else
                    LibraryPillButton(
                      label: 'New Playlist',
                      icon: Icons.add_rounded,
                      onPressed: () => _openNewPlaylist(context),
                    ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  for (final t in LibraryTab.values) ...[
                    FilterChip(
                      selected: tab == t,
                      showCheckmark: false,
                      label: Text(t.label),
                      labelStyle: text.labelLarge!.copyWith(
                        color: tab == t ? Colors.black : AoneColors.dim,
                      ),
                      backgroundColor: AoneColors.glass,
                      selectedColor: Colors.white,
                      side: BorderSide.none,
                      onSelected: (_) => ref.read(libraryTabProvider.notifier).select(t),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: switch (tab) {
                LibraryTab.all => _AllTab(
                    songs: songs,
                    likedCount: liked.length,
                    localCount: local.length,
                    downloadedCount: downloaded.length,
                    playlists: playlists,
                    onLikedTap: onLikedTap,
                    onOpenTab: (t) => ref.read(libraryTabProvider.notifier).select(t),
                    onPlaylistTap: (id) => _openPlaylist(context, id),
                    onSongTap: onSongTap,
                    onSongMore: onSongMore,
                  ),
                LibraryTab.playlists => _PlaylistsTab(
                    likedCount: liked.length,
                    playlists: playlists,
                    onLikedTap: onLikedTap,
                    onPlaylistTap: (id) => _openPlaylist(context, id),
                    onNewPlaylist: () => _openNewPlaylist(context),
                  ),
                LibraryTab.downloaded => _SongsListTab(
                    songs: downloaded,
                    emptyTitle: 'No downloaded songs yet',
                    emptyMessage: 'Songs you download for offline play will show up here.',
                    onSongTap: onSongTap,
                    onSongMore: onSongMore,
                  ),
                LibraryTab.phone => OnMyPhoneTab(
                    onSongTap: onSongTap,
                    onSongMore: onSongMore,
                  ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AllTab extends StatelessWidget {
  const _AllTab({
    required this.songs,
    required this.likedCount,
    required this.localCount,
    required this.downloadedCount,
    required this.playlists,
    this.onLikedTap,
    required this.onOpenTab,
    this.onPlaylistTap,
    this.onSongTap,
    this.onSongMore,
  });

  final List<Song> songs;
  final int likedCount;
  final int localCount;
  final int downloadedCount;
  final List<PlaylistSummary> playlists;
  final VoidCallback? onLikedTap;
  final ValueChanged<LibraryTab> onOpenTab;
  final ValueChanged<String>? onPlaylistTap;
  final ValueChanged<Song>? onSongTap;
  final ValueChanged<Song>? onSongMore;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
              childAspectRatio: 0.78,
            ),
            delegate: SliverChildListDelegate([
              LibraryIconCard(
                icon: Icons.favorite_rounded,
                title: 'Liked Songs',
                subtitle: tracksLabel(likedCount),
                hero: true,
                onTap: onLikedTap ?? () => onOpenTab(LibraryTab.playlists),
              ),
              LibraryIconCard(
                icon: Icons.phone_android_rounded,
                title: 'On my phone',
                subtitle: tracksLabel(localCount),
                onTap: () => onOpenTab(LibraryTab.phone),
              ),
              LibraryIconCard(
                icon: Icons.download_done_rounded,
                title: 'Downloaded',
                subtitle: '${tracksLabel(downloadedCount)} • Offline',
                onTap: () => onOpenTab(LibraryTab.downloaded),
              ),
              for (final summary in playlists)
                LibraryPlaylistCard(
                  summary: summary,
                  onTap: () => onPlaylistTap?.call(summary.playlist.id),
                ),
            ]),
          ),
        ),
        if (songs.isEmpty)
          const SliverToBoxAdapter(
            child: _EmptyState(
              title: 'No songs in your library yet',
              message: 'Add songs from Search or scan your phone to fill your library.',
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text('All Songs', style: text.titleMedium),
            ),
          ),
          SliverList.builder(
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
                onTap: () => onSongTap?.call(song),
                onMore: onSongMore == null ? null : () => onSongMore!(song),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ],
    );
  }
}

class _PlaylistsTab extends StatelessWidget {
  const _PlaylistsTab({
    required this.likedCount,
    required this.playlists,
    this.onLikedTap,
    this.onPlaylistTap,
    this.onNewPlaylist,
  });

  final int likedCount;
  final List<PlaylistSummary> playlists;
  final VoidCallback? onLikedTap;
  final ValueChanged<String>? onPlaylistTap;
  final VoidCallback? onNewPlaylist;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        // Liked Songs is always pinned first in the Playlists tab.
        InkWell(
          onTap: onLikedTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const LibraryArtwork(
                    size: 56,
                    icon: Icons.favorite_rounded,
                    gradient: AoneColors.likedTile,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Liked Songs', maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyLarge),
                      Text(
                        tracksLabel(likedCount),
                        style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        for (final summary in playlists)
          InkWell(
            onTap: () => onPlaylistTap?.call(summary.playlist.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LibraryArtwork(url: summary.firstArt, size: 56),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.playlist.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyLarge,
                        ),
                        Text(
                          tracksLabel(summary.songCount),
                          style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (playlists.isEmpty)
          _EmptyState(
            title: 'No playlists yet',
            message: 'Make one and fill it with songs from Search, your phone, or downloads.',
            actionLabel: 'New Playlist',
            onAction: onNewPlaylist,
          ),
      ],
    );
  }
}

class _SongsListTab extends StatelessWidget {
  const _SongsListTab({
    required this.songs,
    required this.emptyTitle,
    required this.emptyMessage,
    this.onSongTap,
    this.onSongMore,
  });

  final List<Song> songs;
  final String emptyTitle;
  final String emptyMessage;
  final ValueChanged<Song>? onSongTap;
  final ValueChanged<Song>? onSongMore;

  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) {
      return _EmptyState(
        title: emptyTitle,
        message: emptyMessage,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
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
          onTap: () => onSongTap?.call(song),
          onMore: onSongMore == null ? null : () => onSongMore!(song),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleMedium),
          const SizedBox(height: 6),
          Text(message, style: text.bodyMedium!.copyWith(color: AoneColors.dim)),
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            LibraryPillButton(label: actionLabel!, onPressed: onAction ?? () {}),
          ],
        ],
      ),
    );
  }
}
