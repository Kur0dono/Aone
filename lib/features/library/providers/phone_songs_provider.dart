import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/models/song.dart';
import '../../../data/repositories/song_repository.dart';
import '../../../data/services/phone_songs_service.dart';
import 'library_provider.dart';

const String _kPhoneSortKey = 'phoneSort';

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

  Future<PhoneSort> _loadSavedSort() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_kPhoneSortKey);
      return PhoneSort.values.firstWhere(
        (s) => s.name == name,
        orElse: () => PhoneSort.recent,
      );
    } catch (_) {
      return state.sort;
    }
  }

  Future<void> _saveSort(PhoneSort sort) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPhoneSortKey, sort.name);
    } catch (_) {
      // Failing to persist sort preference should not block sorting.
    }
  }

  /// Checks whether audio permission is granted, refreshes from MediaStore if so,
  /// and loads saved local songs immediately so the tab does not open empty.
  Future<void> checkPermission() async {
    final service = ref.read(phoneSongsServiceProvider);
    final sort = await _loadSavedSort();
    final granted = await service.hasPermission();
    if (!granted) {
      state = state.copyWith(
        checked: true,
        hasPermission: false,
        sort: sort,
        songs: const [],
        clearError: true,
      );
      return;
    }

    final repo = ref.read(songRepositoryProvider);
    final initial = await repo.getLocalSongs(sort: sort);
    state = state.copyWith(
      checked: true,
      hasPermission: true,
      sort: sort,
      songs: initial,
      clearError: true,
    );

    try {
      final queried = await service.querySongs();
      if (queried != null) {
        await repo.syncLocalSongs(queried, isGone: service.isFileGone);
        final refreshed = await repo.getLocalSongs(sort: state.sort);
        state = state.copyWith(songs: refreshed, clearError: true);
        ref.invalidate(songsProvider);
        ref.invalidate(localSongsProvider);
      }
    } catch (_) {
      // Keep showing already-saved local songs if a background refresh fails.
    }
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

  /// Runs a full scan of the phone's audio folders and syncs the local database safely.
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
      final scanned = await service.scanSongs();
      if (scanned == null) {
        state = state.copyWith(scanning: false, clearError: true);
        return;
      }
      final repo = ref.read(songRepositoryProvider);
      await repo.syncLocalSongs(scanned, isGone: service.isFileGone);
      final local = await repo.getLocalSongs(sort: state.sort);
      state = state.copyWith(scanning: false, songs: local, clearError: true);
      ref.invalidate(songsProvider);
      ref.invalidate(localSongsProvider);
    } catch (_) {
      state = state.copyWith(scanning: false, error: 'Could not scan phone songs.');
    }
  }

  /// Changes the sort order, persists it, and reloads local songs from the database.
  Future<void> setSort(PhoneSort sort) async {
    if (sort == state.sort) return;
    state = state.copyWith(sort: sort);
    await _saveSort(sort);
    if (!state.hasPermission) return;
    final local = await ref.read(songRepositoryProvider).getLocalSongs(sort: sort);
    state = state.copyWith(songs: local);
  }
}

final phoneSongsProvider = NotifierProvider<PhoneSongsNotifier, PhoneSongsState>(
  PhoneSongsNotifier.new,
);
