import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../data/repositories/song_repository.dart';

/// The four tabs inside the Library screen.
enum LibraryTab {
  all('All'),
  playlists('Playlists'),
  downloaded('Downloaded'),
  phone('On my phone');

  const LibraryTab(this.label);
  final String label;
}

/// Currently selected Library tab.
class LibraryTabNotifier extends Notifier<LibraryTab> {
  @override
  LibraryTab build() => LibraryTab.all;

  void select(LibraryTab tab) => state = tab;
}

final libraryTabProvider = NotifierProvider<LibraryTabNotifier, LibraryTab>(LibraryTabNotifier.new);

/// Playlist cards with song count and first cover image.
final playlistSummariesProvider = FutureProvider<List<PlaylistSummary>>((ref) {
  ref.watch(playlistsProvider);
  return ref.watch(playlistRepositoryProvider).getPlaylistSummaries();
});

/// Songs downloaded for offline playback.
final downloadedSongsProvider = FutureProvider<List<Song>>((ref) {
  ref.watch(songsProvider);
  return ref.watch(songRepositoryProvider).getDownloadedSongs();
});

/// Songs stored locally on the phone.
final localSongsProvider = FutureProvider<List<Song>>((ref) {
  ref.watch(songsProvider);
  return ref.watch(songRepositoryProvider).getLocalSongs();
});
