import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/playlist.dart';

/// Formats song counts consistently, e.g. "0 tracks", "1 track", "12 tracks".
String tracksLabel(int count) => count == 1 ? '1 track' : '$count tracks';

/// Pill-shaped action button used in the Library header and empty states.
class LibraryPillButton extends StatelessWidget {
  const LibraryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = true,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final bg = primary ? Colors.white : AoneColors.raised;
    final fg = primary ? Colors.black : Colors.white;
    final style = Theme.of(context).textTheme.labelLarge!.copyWith(color: fg);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 6),
              ],
              Text(label, style: style),
            ],
          ),
        ),
      ),
    );
  }
}

/// Square icon tile used for Liked Songs, On my phone, and Downloaded in the All grid.
class LibraryIconCard extends StatelessWidget {
  const LibraryIconCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.hero = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: hero ? AoneColors.likedTile : null,
                  color: hero ? null : AoneColors.frostTile,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 24,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hero ? const Color(0x1AFFFFFF) : const Color(0x99353535),
                    ),
                    child: Icon(icon, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodyMedium!.copyWith(color: AoneColors.dim),
          ),
        ],
      ),
    );
  }
}

/// Square playlist card for the All grid.
class LibraryPlaylistCard extends StatelessWidget {
  const LibraryPlaylistCard({
    super.key,
    required this.summary,
    required this.onTap,
  });

  final PlaylistSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LibraryArtwork(url: summary.firstArt),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            summary.playlist.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleMedium,
          ),
          Text(
            tracksLabel(summary.songCount),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodyMedium!.copyWith(color: AoneColors.dim),
          ),
        ],
      ),
    );
  }
}

/// Rounded artwork square with a music-note placeholder.
class LibraryArtwork extends StatelessWidget {
  const LibraryArtwork({
    super.key,
    this.url,
    this.size,
    this.icon = Icons.music_note_rounded,
    this.gradient,
  });

  final String? url;
  final double? size;
  final IconData icon;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: gradient == null ? AoneColors.raised : null,
        gradient: gradient,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Icon(icon, color: gradient == null ? AoneColors.faint : Colors.white),
          if (url != null && url!.isNotEmpty)
            CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              fadeInDuration: Duration.zero,
              errorWidget: (context, url, error) => const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}
