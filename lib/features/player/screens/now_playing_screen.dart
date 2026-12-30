import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/page_glow.dart';
import '../../../data/services/play_queue.dart';
import '../../../data/services/player_service.dart';
import '../widgets/queue_sheet.dart';

/// The full-screen player (#11), like the Kotlin app's NowPlayingScreen.kt.
class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(nowPlayingProvider);
    final text = Theme.of(context).textTheme;
    final art = song?.thumbnail;
    const noArt = ColoredBox(
      color: AoneColors.raised,
      child: Icon(Icons.music_note_rounded, size: 96, color: AoneColors.faint),
    );

    return Scaffold(
      backgroundColor: AoneColors.deep,
      body: Stack(
        children: [
          const PageGlow(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Close player',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Now Playing',
                          style: text.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Queue',
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          showDragHandle: true,
                          backgroundColor: AoneColors.deep,
                          builder: (_) => const FractionallySizedBox(
                            heightFactor: 0.85,
                            child: QueueSheet(),
                          ),
                        ),
                        icon: const Icon(
                          Icons.queue_music_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(32),
                          child: art != null && art.startsWith('http')
                              ? CachedNetworkImage(
                                  imageUrl: art,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => noArt,
                                )
                              : noArt,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song?.title ?? 'Nothing playing',
                          style: text.headlineMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          song?.artist.toUpperCase() ?? '',
                          style: text.labelMedium!.copyWith(
                            color: AoneColors.dim,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (song != null) ...[
                    _SeekBar(key: ValueKey(song.id), total: song.duration),
                    const SizedBox(height: 12),
                    const _Controls(),
                  ],
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar({super.key, required this.total});

  final Duration total;

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  /// Where the finger is while dragging, from 0 to 1.
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final player = ref.read(playerServiceProvider);
    final style = Theme.of(context).textTheme.labelSmall!
        .copyWith(color: AoneColors.dim);
    final total = widget.total.inMilliseconds;

    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (context, snapshot) {
        final played = total > 0
            ? ((snapshot.data?.inMilliseconds ?? 0) / total).clamp(0.0, 1.0)
            : 0.0;
        final value = _drag ?? played;
        final position = Duration(milliseconds: (value * total).round());

        return Column(
          children: [
            Slider(
              value: value,
              activeColor: Colors.white,
              inactiveColor: AoneColors.rail,
              onChanged: (v) => setState(() => _drag = v),
              onChangeEnd: (v) async {
                await player.seek(Duration(milliseconds: (v * total).round()));
                if (mounted) {
                  setState(() => _drag = null);
                }
              },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDuration(position), style: style),
                Text(
                  '-${formatDuration(widget.total - position)}',
                  style: style,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.read(playerServiceProvider);

    // Rebuilds when shuffle or repeat changes.
    return StreamBuilder<void>(
      stream: player.changes,
      builder: (context, _) {
        final queue = player.queue;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Shuffle',
              onPressed: player.toggleShuffle,
              icon: Icon(
                Icons.shuffle_rounded,
                color: queue.shuffle ? Colors.white : AoneColors.faint,
              ),
            ),
            IconButton(
              tooltip: 'Previous',
              iconSize: 36,
              onPressed: player.previous,
              icon: const Icon(
                Icons.skip_previous_rounded,
                color: Colors.white,
              ),
            ),
            StreamBuilder<PlayerState>(
              stream: player.playerStateStream,
              builder: (context, snapshot) {
                final state = snapshot.data;
                final playing =
                    state != null &&
                    state.playing &&
                    state.processingState != ProcessingState.completed;
                return IconButton.filled(
                  tooltip: playing ? 'Pause' : 'Play',
                  iconSize: 36,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: playing ? player.pause : player.resume,
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Next',
              iconSize: 36,
              onPressed: player.next,
              icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
            ),
            IconButton(
              tooltip: 'Repeat',
              onPressed: player.cycleRepeat,
              icon: Icon(
                queue.repeat == QueueRepeat.one
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                color: queue.repeat == QueueRepeat.off
                    ? AoneColors.faint
                    : Colors.white,
              ),
            ),
          ],
        );
      },
    );
  }
}
