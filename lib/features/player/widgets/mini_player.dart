import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/player_service.dart';
import '../screens/now_playing_screen.dart';

/// The small player above the tab bar (#12). Hidden until a song is chosen.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(nowPlayingProvider);
    if (song == null) {
      return const SizedBox.shrink();
    }
    final player = ref.read(playerServiceProvider);
    final text = Theme.of(context).textTheme;
    final art = song.thumbnail;
    const noArt = ColoredBox(color: AoneColors.raised);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const NowPlayingScreen())),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        color: AoneColors.miniPlayer,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 40,
                    child: art != null && art.startsWith('http')
                        ? CachedNetworkImage(
                            imageUrl: art,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => noArt,
                          )
                        : noArt,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          style: text.labelLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          song.artist.toUpperCase(),
                          style: text.labelSmall!.copyWith(
                            color: AoneColors.dim,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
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
                        onPressed: playing ? player.pause : player.resume,
                        icon: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Next',
                    onPressed: player.next,
                    icon: const Icon(
                      Icons.skip_next_rounded,
                      color: AoneColors.dim,
                    ),
                  ),
                ],
              ),
            ),
            StreamBuilder<Duration>(
              stream: player.positionStream,
              builder: (context, snapshot) {
                final total = song.duration.inMilliseconds;
                final position = snapshot.data?.inMilliseconds ?? 0;
                return LinearProgressIndicator(
                  value: total > 0 ? (position / total).clamp(0.0, 1.0) : 0,
                  minHeight: 2,
                  color: Colors.white,
                  backgroundColor: AoneColors.rail,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
