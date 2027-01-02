import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/page_glow.dart';
import '../../../core/widgets/song_row.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../data/repositories/song_repository.dart';
import '../providers/playlist_validation.dart';

/// Full-screen page for creating a new playlist with an optional description
/// and initial tracks picked from the library.
class NewPlaylistScreen extends ConsumerStatefulWidget {
  const NewPlaylistScreen({
    super.key,
    this.initialSongIds = const [],
    this.onCreated,
  });

  final List<String> initialSongIds;
  final ValueChanged<String>? onCreated;

  @override
  ConsumerState<NewPlaylistScreen> createState() => _NewPlaylistScreenState();
}

class _NewPlaylistScreenState extends ConsumerState<NewPlaylistScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final Set<String> _pickedIds = {};
  bool _titleError = false;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _pickedIds.addAll(widget.initialSongIds);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _toggleSong(String songId) {
    setState(() {
      if (_pickedIds.contains(songId)) {
        _pickedIds.remove(songId);
      } else {
        _pickedIds.add(songId);
      }
    });
  }

  Future<void> _create() async {
    final validTitle = validatePlaylistTitle(_titleController.text);
    if (validTitle == null) {
      setState(() => _titleError = true);
      return;
    }

    setState(() => _creating = true);
    final desc = normalizePlaylistDescription(_descriptionController.text);
    final playlistsNotifier = ref.read(playlistsProvider.notifier);
    final playlist = await playlistsNotifier.create(title: validTitle, description: desc);
    for (final songId in _pickedIds) {
      await playlistsNotifier.addSong(playlist.id, songId);
    }

    if (!mounted) return;
    if (widget.onCreated != null) {
      widget.onCreated!(playlist.id);
    } else {
      Navigator.of(context).pop(playlist.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final songs = ref.watch(songsProvider).value ?? const <Song>[];
    final text = Theme.of(context).textTheme;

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
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: _creating ? null : () => Navigator.of(context).pop(),
                        child: const Text('Cancel', style: TextStyle(color: AoneColors.dim)),
                      ),
                      Expanded(
                        child: Text(
                          'New Playlist',
                          style: text.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(width: 72),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: TextField(
                    controller: _titleController,
                    maxLength: kPlaylistTitleMax,
                    style: text.titleMedium,
                    cursorColor: Colors.white,
                    onChanged: (_) {
                      if (_titleError) setState(() => _titleError = false);
                      setState(() {});
                    },
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: AoneColors.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      labelText: _titleError
                          ? 'GIVE YOUR PLAYLIST A TITLE'
                          : 'PLAYLIST TITLE ${_titleController.text.length}/$kPlaylistTitleMax',
                      labelStyle: text.labelSmall!.copyWith(
                        color: _titleError ? const Color(0xFFFF8A80) : AoneColors.dim,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: TextField(
                    controller: _descriptionController,
                    maxLength: kPlaylistDescriptionMax,
                    minLines: 2,
                    maxLines: 3,
                    cursorColor: Colors.white,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: AoneColors.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      labelText:
                          'DESCRIPTION ${_descriptionController.text.length}/$kPlaylistDescriptionMax',
                      labelStyle: text.labelSmall!.copyWith(color: AoneColors.dim),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    children: [
                      Text('Add initial tracks', style: text.titleMedium),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AoneColors.raised,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_pickedIds.length} added',
                          style: text.labelSmall!.copyWith(color: AoneColors.dim),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: songs.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            'Add songs now, or add them later.',
                            style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                          ),
                        )
                      : ListView.builder(
                          itemCount: songs.length,
                          itemBuilder: (context, index) {
                            final song = songs[index];
                            final added = _pickedIds.contains(song.id);
                            return SongRow(
                              title: song.title,
                              artist: song.artist,
                              artUrl: song.thumbnail,
                              duration: song.duration,
                              onTap: () => _toggleSong(song.id),
                              trailing: IconButton(
                                onPressed: () => _toggleSong(song.id),
                                icon: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: added ? Colors.white : AoneColors.raised,
                                  ),
                                  child: Icon(
                                    added ? Icons.check_rounded : Icons.add_rounded,
                                    size: 18,
                                    color: added ? Colors.black : Colors.white,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: _creating ? null : _create,
                      icon: const Icon(Icons.playlist_add_rounded),
                      label: Text(
                        'Create Playlist',
                        style: text.labelLarge!.copyWith(color: Colors.black),
                      ),
                    ),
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
