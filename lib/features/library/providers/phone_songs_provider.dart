import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/song.dart';
import '../../../data/repositories/song_repository.dart';
import '../../../data/services/phone_songs_service.dart';
import 'library_provider.dart';

/// UI state for the "On my phone" tab.
class PhoneSongsState {
  const PhoneSongsState({
    this.checked = false,
    this.hasPermission = false,
    this.scanning = false,
    this.sort = PhoneSort.recent,
    this.songs = const [],
    this.error,
  });

  final bool checked;
  final bool hasPermission;
  final bool scanning;
  final PhoneSort sort;
  final List<Song> songs;
  final String? error;

  int get totalBytes => songs.fold<int>(0, (sum, s) => sum + (s.size ?? 0));

  PhoneSongsState copyWith({
    bool? checked,
    bool? hasPermission,
    bool? scanning,
    PhoneSort? sort,
    List<Song>? songs,
    String? error,
    bool clearError = false,
  }) {
    return PhoneSongsState(
      checked: checked ?? this.checked,
      hasPermission: hasPermission ?? this.hasPermission,
      scanning: scanning ?? this.scanning,
      sort: sort ?? this.sort,
      songs: songs ?? this.songs,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Manages permission checks, device scanning, and sorting for local phone songs.
class PhoneSongsNotifier extends Notifier<PhoneSongsState> {
  @override
  PhoneSongsState build() => const PhoneSongsState();

  /// Checks whether audio permission is already granted and loads saved local songs.
  Future<void> checkPermission() async {
    final service = ref.read(phoneSongsServiceProvider);
    final granted = await service.hasPermission();
    final saved = granted
        ? await ref.read(songRepositoryProvider).getLocalSongs(sort: state.sort)
        : const <Song>[];
    state = state.copyWith(
      checked: true,
      hasPermission: granted,
      songs: saved,
      clearError: true,
    );
  }

  /// Requests audio permission and scans the device if granted.
  Future<void> requestPermissionAndScan() async {
    final service = ref.read(phoneSongsServiceProvider);
    final granted = await service.requestPermission();
    state = state.copyWith(checked: true, hasPermission: granted, clearError: true);
    if (granted) {
      await scan();
    }
  }

  /// Scans the phone for audio files and updates the local database safely.
  Future<void> scan() async {
    if (state.scanning) return;
    final service = ref.read(phoneSongsServiceProvider);
    final granted = await service.hasPermission();
    if (!granted) {
      state = state.copyWith(checked: true, hasPermission: false);
      return;
    }

    state = state.copyWith(checked: true, hasPermission: true, scanning: true, clearError: true);
    try {
      final scanned = await service.querySongs();
      final repo = ref.read(songRepositoryProvider);
      await repo.syncLocalSongs(scanned, isGone: service.isFileGone);
      final local = await repo.getLocalSongs(sort: state.sort);
      state = state.copyWith(scanning: false, songs: local, clearError: true);
      ref.invalidate(songsProvider);
      ref.invalidate(localSongsProvider);
    } catch (e) {
      state = state.copyWith(scanning: false, error: 'Could not scan phone songs.');
    }
  }

  /// Changes the sort order and reloads local songs from the database.
  Future<void> setSort(PhoneSort sort) async {
    if (sort == state.sort) return;
    state = state.copyWith(sort: sort);
    if (!state.hasPermission) return;
    final local = await ref.read(songRepositoryProvider).getLocalSongs(sort: sort);
    state = state.copyWith(songs: local);
  }
}

final phoneSongsProvider = NotifierProvider<PhoneSongsNotifier, PhoneSongsState>(
  PhoneSongsNotifier.new,
);
