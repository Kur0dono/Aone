import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/aone_style.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/yt_track.dart';

/// The song from a pasted YouTube link, with Play and Download (Kotlin app: LinkCard in SearchScreen.kt).
class LinkCard extends StatelessWidget {
  const LinkCard({super.key, required this.stream, required this.onPlay, required this.onDownload});

  final YtStream stream;
  final VoidCallback onPlay;
  final VoidCallback onDownload;

  static const _radius = BorderRadius.all(Radius.circular(24));

  @override
  Widget build(BuildContext context) {
    final quality = qualityLabel(stream.codec, stream.bitrateKbps);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Color(0xFF1F1F1F),
        borderRadius: _radius,
        boxShadow: [BoxShadow(color: Color(0x40000000), offset: Offset(0, 6), blurRadius: 18)],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: _radius,
        border: Border.all(color: const Color(0x4D444748)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // shortcut: own copy of the song row's art and quality chip, so song_row.dart stays untouched
              // until the theme (#5) is merged; then share them from lib/core/widgets/
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 64,
                  height: 64,
                  color: AoneStyle.raised,
                  child: CachedNetworkImage(
                    imageUrl: stream.track.thumbnail,
                    fit: BoxFit.cover,
                    fadeInDuration: Duration.zero,
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.music_note_rounded, size: 64 / 2.5, color: AoneStyle.faint),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('DIRECT STREAM', style: AoneStyle.labelSmall),
                        if (quality != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(color: AoneStyle.raised, borderRadius: BorderRadius.circular(4)),
                            child: Text(quality, style: AoneStyle.labelSmall),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      stream.track.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AoneStyle.titleMedium,
                    ),
                    Text(
                      stream.track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AoneStyle.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // icon right against the label, as in the Kotlin app (FilledButton.icon would add a gap)
              FilledButton(
                onPressed: onPlay,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  textStyle: AoneStyle.labelLarge,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [Icon(Icons.play_arrow_rounded, size: 24), Text('Play')],
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: onDownload,
                style: FilledButton.styleFrom(
                  backgroundColor: AoneStyle.raised,
                  foregroundColor: AoneStyle.text,
                  textStyle: AoneStyle.labelLarge,
                ),
                child: const Text('Download'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
