import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/aone_style.dart';
import '../utils/format.dart';

/// One song line, used by every list (Search, Home, Library, playlists, queue…).
/// Same as the Kotlin app's SongRow: art, title, artist · quality · size, length, then [trailing] and ⋮.
/// Leave out what a list doesn't have (no [duration] = no length; no [onMore] = no ⋮ button).
class SongRow extends StatelessWidget {
  const SongRow({
    super.key,
    required this.title,
    required this.artist,
    required this.onTap,
    this.artUrl,
    this.artwork,
    this.onLongPress,
    this.duration,
    this.codec,
    this.bitrateKbps,
    this.sizeBytes,
    this.trailing,
    this.onMore,
  });

  final String title;
  final String artist;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Web image (e.g. a YouTube thumbnail).
  final String? artUrl;

  /// Use instead of [artUrl] when the art isn't a web image (e.g. phone-song art from on_audio_query_pluse).
  final Widget? artwork;

  final Duration? duration;

  /// Real format for the quality chip, e.g. codec "AAC" + 129 → "AAC 129K". No codec = no chip.
  final String? codec;
  final int? bitrateKbps;
  final int? sizeBytes;

  /// Extra buttons before ⋮, e.g. the download button.
  final Widget? trailing;

  /// Opens the song options sheet. Null hides the ⋮ button.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final quality = qualityLabel(codec, bitrateKbps);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          children: [
            _Art(url: artUrl, child: artwork),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AoneStyle.bodyLarge),
                    Row(
                      children: [
                        Flexible(
                          child: Text(artist,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: AoneStyle.bodyMedium),
                        ),
                        if (quality != null) ...[const SizedBox(width: 6), _QualityChip(quality)],
                        if (sizeBytes != null) ...[
                          const SizedBox(width: 6),
                          Text(formatSize(sizeBytes!), maxLines: 1, style: AoneStyle.bodyMedium),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (duration != null && duration! > Duration.zero) ...[
              Text(formatDuration(duration!), style: AoneStyle.bodyMedium),
              const SizedBox(width: 4),
            ],
            ?trailing,
            if (onMore != null)
              IconButton(
                onPressed: onMore,
                tooltip: 'More options',
                icon: const Icon(Icons.more_vert_rounded, color: AoneStyle.dim),
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// 48×48 art with rounded corners and a music-note placeholder underneath.
class _Art extends StatelessWidget {
  const _Art({this.url, this.child});
  final String? url;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 48,
        height: 48,
        color: AoneStyle.raised,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Icon(Icons.music_note_rounded, size: 48 / 2.5, color: AoneStyle.faint),
            if (child != null)
              child!
            else if (url != null)
              CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                fadeInDuration: Duration.zero,
                errorWidget: (context, url, error) => const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}

class _QualityChip extends StatelessWidget {
  const _QualityChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(color: AoneStyle.raised, borderRadius: BorderRadius.circular(4)),
      child: Text(label, style: AoneStyle.labelSmall),
    );
  }
}
