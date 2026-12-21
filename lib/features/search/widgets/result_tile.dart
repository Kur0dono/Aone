import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/format_duration.dart';
import '../../../data/models/yt_track.dart';
import 'search_style.dart';

/// One search result row, as the Kotlin app's SongRow: art, title, artist, then the length.
class ResultTile extends StatelessWidget {
  const ResultTile({super.key, required this.track, required this.onTap});

  final YtTrack track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        // right = 20 + 4 after the length + 8 the Kotlin row keeps when there is no options button
        padding: const EdgeInsets.fromLTRB(20, 8, 32, 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 48,
                height: 48,
                color: SearchStyle.raised,
                alignment: Alignment.center,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const Icon(Icons.music_note_rounded, size: 48 / 2.5, color: SearchStyle.faint),
                    CachedNetworkImage(
                      imageUrl: track.thumbnail,
                      fit: BoxFit.cover,
                      fadeInDuration: Duration.zero,
                      errorWidget: (context, url, error) => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SearchStyle.bodyLarge),
                    Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: SearchStyle.bodyMedium),
                  ],
                ),
              ),
            ),
            Text(formatDuration(track.duration), style: SearchStyle.bodyMedium),
          ],
        ),
      ),
    );
  }
}
