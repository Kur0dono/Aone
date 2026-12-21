import 'package:material_ui/material_ui.dart';

/// Colors and text styles from the Kotlin Aone app (ui/theme/Theme.kt), used by Search and the shared song row.
// shortcut: stand-in until the theme (#5, Soleyana) has these in app_theme.dart; then use that and delete this file
abstract final class AoneStyle {
  static const text = Color(0xFFE2E2E2);
  static const dim = Color(0xFFC4C7C8);
  static const faint = Color(0xFF8A8D8E);
  static const raised = Color(0xFF2A2A2A);

  // The fonts are variable fonts: fontVariations picks the weight, fontWeight keeps fallbacks right.
  static const titleLarge = TextStyle(
      letterSpacing: 0, // Flutter's defaults add spacing the Kotlin styles don't have
      fontFamily: 'PlusJakartaSans',
      fontSize: 22,
      height: 28 / 22,
      fontWeight: FontWeight.w600,
      fontVariations: [FontVariation('wght', 600)],
      color: text);
  static const titleMedium = TextStyle(
      letterSpacing: 0,
      fontFamily: 'PlusJakartaSans',
      fontSize: 18,
      height: 24 / 18,
      fontWeight: FontWeight.w600,
      fontVariations: [FontVariation('wght', 600)],
      color: text);
  static const bodyLarge = TextStyle(
      letterSpacing: 0,
      fontFamily: 'Inter',
      fontSize: 15,
      height: 20 / 15,
      fontWeight: FontWeight.w500,
      fontVariations: [FontVariation('wght', 500)],
      color: text);
  static const bodyMedium = TextStyle(
      letterSpacing: 0,
      fontFamily: 'Inter',
      fontSize: 13,
      height: 18 / 13,
      fontWeight: FontWeight.w400,
      fontVariations: [FontVariation('wght', 400)],
      color: dim);
  static const labelLarge = TextStyle(
      letterSpacing: 0,
      fontFamily: 'Inter',
      fontSize: 14,
      height: 18 / 14,
      fontWeight: FontWeight.w600,
      fontVariations: [FontVariation('wght', 600)]);
  static const labelSmall = TextStyle(
      letterSpacing: 0.4,
      fontFamily: 'Inter',
      fontSize: 10,
      height: 12 / 10,
      fontWeight: FontWeight.w500,
      fontVariations: [FontVariation('wght', 500)],
      color: dim);
}
