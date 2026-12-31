/// Maximum length for a playlist title (matches Kotlin app).
const int kPlaylistTitleMax = 60;

/// Maximum length for a playlist description (matches Kotlin app).
const int kPlaylistDescriptionMax = 150;

/// Returns the trimmed title capped at [kPlaylistTitleMax], or null when blank.
String? validatePlaylistTitle(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  return trimmed.length > kPlaylistTitleMax ? trimmed.substring(0, kPlaylistTitleMax) : trimmed;
}

/// Returns the trimmed description capped at [kPlaylistDescriptionMax].
String normalizePlaylistDescription(String raw) {
  final trimmed = raw.trim();
  return trimmed.length > kPlaylistDescriptionMax
      ? trimmed.substring(0, kPlaylistDescriptionMax)
      : trimmed;
}
