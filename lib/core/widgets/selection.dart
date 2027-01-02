import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A list row with a checkbox in front while songs are being selected.
/// Use it together with [SelectionBar].
class SelectableRow extends StatelessWidget {
  const SelectableRow({
    super.key,
    required this.selecting,
    required this.selected,
    required this.onToggle,
    required this.child,
  });

  final bool selecting;
  final bool selected;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: selected ? AoneColors.card : Colors.transparent,
    child: Row(
      children: [
        if (selecting)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Checkbox(
              value: selected,
              onChanged: (_) => onToggle(),
              activeColor: Colors.white,
              checkColor: Colors.black,
              side: const BorderSide(color: AoneColors.dim, width: 2),
            ),
          ),
        Expanded(child: child),
      ],
    ),
  );
}

/// Floating bar shown while songs are selected: cancel, count, All/None, queue, add to playlist, then [extra].
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.count,
    required this.total,
    required this.onCancel,
    required this.onAll,
    required this.onQueue,
    this.onAddToPlaylist,
    this.extra,
  });

  final int count;
  final int total;
  final VoidCallback onCancel;

  /// Select all songs (true) or none (false).
  final ValueChanged<bool> onAll;
  final VoidCallback onQueue;

  /// Null hides the button.
  final VoidCallback? onAddToPlaylist;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Material(
      color: AoneColors.raised,
      elevation: 16,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            IconButton(
              onPressed: onCancel,
              tooltip: 'Cancel selection',
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
            Expanded(child: Text('$count selected', style: Theme.of(context).textTheme.labelLarge)),
            TextButton(
              onPressed: () => onAll(count != total),
              child: Text(count == total ? 'None' : 'All', style: const TextStyle(color: AoneColors.dim)),
            ),
            IconButton(
              onPressed: onQueue,
              tooltip: 'Add to queue',
              icon: const Icon(Icons.queue_music_rounded, color: Colors.white),
            ),
            if (onAddToPlaylist != null)
              IconButton(
                onPressed: onAddToPlaylist,
                tooltip: 'Add to playlist',
                icon: const Icon(Icons.playlist_add_rounded, color: Colors.white),
              ),
            ?extra,
          ],
        ),
      ),
    ),
  );
}
