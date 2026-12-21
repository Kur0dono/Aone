/// 3:05, or 1:02:09 when it is an hour or longer.
String formatDuration(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// 4.2 MB. Decimal units, like Android's own storage screens.
String formatSize(int bytes) => bytes >= 1000000000
    ? '${(bytes / 1e9).toStringAsFixed(1)} GB'
    : bytes >= 1000000
        ? '${(bytes / 1e6).toStringAsFixed(1)} MB'
        : '${bytes ~/ 1000} KB';

/// The real codec and bitrate, e.g. "AAC 129K". Null when the codec is unknown.
String? qualityLabel(String? codec, int? kbps) {
  if (codec == null || codec.trim().isEmpty) return null;
  return kbps != null && kbps > 0 ? '$codec ${kbps}K' : codec;
}
