import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../data/models/yt_track.dart';
import '../../../data/services/download_service.dart';

/// The song from a pasted YouTube link, with Play and Download.
class LinkCard extends StatelessWidget {
  const LinkCard({
    super.key,
    required this.stream,
    required this.onPlay,
    required this.download,
    required this.onDownload,
  });

  final YtStream stream;
  final VoidCallback onPlay;
  final DownloadState download;
  final VoidCallback onDownload;

  static const _radius = BorderRadius.all(Radius.circular(24));

  @override
  Widget build(BuildContext context) {
    final quality = qualityLabel(stream.codec, stream.bitrateKbps);
    final text = Theme.of(context).textTheme;
    final label = text.labelSmall!.copyWith(color: AoneColors.dim);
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
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 64,
                  height: 64,
                  color: AoneColors.raised,
                  child: CachedNetworkImage(
                    imageUrl: stream.track.thumbnail,
                    fit: BoxFit.cover,
                    fadeInDuration: Duration.zero,
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.music_note_rounded, size: 64 / 2.5, color: AoneColors.faint),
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
                        Text('DIRECT STREAM', style: label),
                        if (quality != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(color: AoneColors.raised, borderRadius: BorderRadius.circular(4)),
                            child: Text(quality, style: label),
                          ),
                        ],
                      ],
                    ),
                    Text(stream.track.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                    Text(
                      stream.track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium!.copyWith(color: AoneColors.dim),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // white with black text from the theme; icon right against the label
              FilledButton(
                onPressed: onPlay,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [Icon(Icons.play_arrow_rounded, size: 24), Text('Play')],
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: onDownload,
                style: FilledButton.styleFrom(backgroundColor: AoneColors.raised, foregroundColor: AoneColors.text),
                child: Text(switch (download) {
                  Downloaded() => 'Downloaded',
                  Downloading() => 'Downloading…',
                  DownloadFailed() => 'Retry download',
                  NotDownloaded() => 'Download',
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
