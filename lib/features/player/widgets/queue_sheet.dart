import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../data/services/play_queue.dart';
import '../../../data/services/player_service.dart';

/// The queue that slides up from Now Playing (#13), like the Kotlin app's QueueScreen.kt.
class QueueSheet extends ConsumerStatefulWidget {
  const QueueSheet({super.key});

  @override
  ConsumerState<QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends ConsumerState<QueueSheet> {
  @override
  Widget build(BuildContext context) {
    final player = ref.read(playerServiceProvider);
    final text = Theme.of(context).textTheme;
    final dim = text.labelSmall!.copyWith(color: AoneColors.dim);

    // Rebuilds when the current song or the queue changes.
    return StreamBuilder<void>(
      stream: player.changes,
      builder: (context, _) {
        final queue = player.queue;
        final current = queue.current;
        final upNext = queue.upNext;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: Text('Queue', style: text.titleLarge)),
                  IconButton(
                    tooltip: 'Shuffle',
                    onPressed: player.toggleShuffle,
                    icon: Icon(
                      Icons.shuffle_rounded,
                      color: queue.shuffle ? Colors.white : AoneColors.faint,
                    ),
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
              ),
            ),
            if (current != null)
              ListTile(
                tileColor: AoneColors.raised,
                title: Text(
                  current.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${current.artist} • ${formatDuration(current.duration)}',
                  maxLines: 1,
                  style: dim,
                ),
                trailing: const Icon(
                  Icons.graphic_eq_rounded,
                  color: Colors.white,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Text('Next up', style: text.titleMedium),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${upNext.length} remaining', style: dim),
                  ),
                  Text('Autoplay', style: dim),
                  const SizedBox(width: 8),
                  Switch(
                    value: player.autoplay,
                    onChanged: (on) => setState(() => player.autoplay = on),
                  ),
                ],
              ),
            ),
            Expanded(
              child: upNext.isEmpty
                  ? Center(
                      child: Text(
                        player.autoplay
                            ? 'Nothing queued. Autoplay will add similar songs.'
                            : 'Nothing queued.',
                        style: dim,
                      ),
                    )
                  : ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      itemCount: upNext.length,
                      onReorderItem: (from, to) =>
                          setState(() => player.moveInQueue(from, to)),
                      itemBuilder: (context, i) {
                        final song = upNext[i];
                        return Dismissible(
                          key: ValueKey('$i-${song.id}'),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) =>
                              setState(() => player.removeFromQueue(i)),
                          background: const ColoredBox(
                            color: Color(0xFF8B1A1A),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: EdgeInsets.only(right: 24),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          child: ListTile(
                            onTap: () => player.jumpTo(i),
                            title: Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              song.artist,
                              maxLines: 1,
                              style: dim,
                            ),
                            trailing: queue.shuffle
                                ? null
                                : ReorderableDragStartListener(
                                    index: i,
                                    child: const Icon(
                                      Icons.drag_handle_rounded,
                                      color: AoneColors.dim,
                                    ),
                                  ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
