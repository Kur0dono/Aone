import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/song.dart';
import '../../data/services/download_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

const _warning = Color(0xFFF5B700);

/// Downloads a YouTube [song], or shows the Not Enough Storage dialog when it wouldn't fit.
/// Does nothing if it's already downloading or downloaded.
Future<void> startDownload(BuildContext context, WidgetRef ref, Song song) async {
  final state = ref.read(downloadStateProvider(song.youtubeId!));
  if (state is Downloading || state is Downloaded) return;
  final downloads = ref.read(downloadsProvider.notifier);
  final needed = estimateBytes(song);
  final storage = await ref.read(downloadServiceProvider).storage();
  if (hasSpaceFor(storage.free, needed)) {
    await downloads.start(song);
  } else if (context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (_) => NotEnoughStorageDialog(neededBytes: needed, storage: storage),
    );
  }
}

/// Download icon of one YouTube song, for a SongRow's `trailing`: arrow, progress ring, tick, or a warning to retry.
class DownloadButton extends ConsumerWidget {
  const DownloadButton(this.song, {super.key});
  final Song song;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(downloadStateProvider(song.youtubeId!))) {
    Downloaded() => const Padding(
      padding: EdgeInsets.all(12),
      child: Icon(Icons.check_circle_rounded, color: Colors.white, semanticLabel: 'Downloaded'),
    ),
    Downloading(:final progress) => SizedBox.square(
      dimension: 48,
      child: Center(
        child: SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(
            value: progress,
            color: Colors.white,
            backgroundColor: progress == null ? null : AoneColors.rail,
            strokeWidth: 2,
            semanticsLabel: 'Downloading',
          ),
        ),
      ),
    ),
    NotDownloaded() => IconButton(
      onPressed: () => startDownload(context, ref, song),
      tooltip: 'Download',
      icon: const Icon(Icons.download_rounded, color: AoneColors.dim),
    ),
    DownloadFailed() => IconButton(
      onPressed: () => startDownload(context, ref, song),
      tooltip: 'Download failed, tap to retry',
      icon: const Icon(Icons.error_outline_rounded, color: _warning),
    ),
  };
}

/// Shown instead of downloading when the phone is too full (docs/design/Search - Not Enough Storage.png).
class NotEnoughStorageDialog extends ConsumerWidget {
  const NotEnoughStorageDialog({super.key, required this.neededBytes, required this.storage});
  final int neededBytes;
  final StorageInfo storage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final used = storage.total - storage.free;
    return Dialog(
      backgroundColor: AoneColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 28,
              backgroundColor: Color(0x33F5B700),
              child: Icon(Icons.sd_card_alert_rounded, color: _warning),
            ),
            const SizedBox(height: 16),
            Text('Not Enough Storage', style: text.titleMedium),
            const SizedBox(height: 8),
            Text(
              "There isn't enough storage space on your device to download this song "
              '(${formatSize(neededBytes)} required). Free up space to continue.',
              textAlign: TextAlign.center,
              style: text.bodyMedium!.copyWith(color: AoneColors.dim),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AoneColors.bg, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Device Storage', style: text.bodyMedium!.copyWith(color: AoneColors.dim)),
                      Text(
                        '${used * 100 ~/ storage.total}% used',
                        style: text.labelMedium!.copyWith(color: _warning),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  StorageBar(storage, color: _warning),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${formatSize(used)} of ${formatSize(storage.total)}',
                        style: text.labelSmall!.copyWith(color: AoneColors.dim),
                      ),
                      Text('${formatSize(storage.free)} free', style: text.labelSmall),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  ref.read(downloadServiceProvider).openStorageSettings();
                  Navigator.pop(context);
                },
                child: const Text('Free Up Space'),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                style: FilledButton.styleFrom(backgroundColor: AoneColors.raised, foregroundColor: AoneColors.text),
                child: const Text('Cancel'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How full the phone is.
class StorageBar extends StatelessWidget {
  const StorageBar(this.storage, {super.key, required this.color});
  final StorageInfo storage;
  final Color color;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: (storage.total - storage.free) / storage.total,
    color: color,
    backgroundColor: AoneColors.rail,
    // round ends, a gap and a dot at the end
    // ignore: deprecated_member_use
    year2023: false,
  );
}
