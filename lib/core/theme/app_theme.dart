import 'package:material_ui/material_ui.dart';

/// Aone's colors, from the Kotlin app (ui/theme/Theme.kt and Atmosphere.kt).
/// Use these instead of typing hex values in screens.
abstract final class AoneColors {
  static const bg = Color(0xFF131313); // page background
  static const deep = Color(0xFF0E0E0E); // edge of the page glow
  static const card = Color(0xFF1C1C1C);
  static const raised = Color(0xFF2A2A2A); // fields, art placeholders, chips
  static const text = Color(0xFFE2E2E2);
  static const dim = Color(0xFFC4C7C8); // secondary text, icons
  static const faint = Color(0xFF8A8D8E); // hints, placeholders
  static const rail = Color(0xFF353535); // lines, progress track
  static const border = Color(0x4D444748); // 1 px outline on fields and cards

  // See-through surfaces. Figma blurs what is behind them; the tint alone looks the same here.
  static const frostPanel = Color(0xB21B1B1B);
  static const frostTile = Color(0xCC1B1B1B);
  static const glass = Color(0x992A2A2A);
  static const miniPlayer = Color(0x33393939);
  static const navBar = Color(0xE50E0E0E);
  static const tileBg = Color(0x990E0E0E);

  /// "Liked Songs" tile: 135° from rgba(57,57,57,.4) through #2a2a2a to #0e0e0e.
  static const likedTile = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x66393939), raised, deep],
    stops: [0, 0.5, 1],
  );

  /// Over Now Playing art: clear from the middle up, rgba(14,14,14,.6) at the bottom.
  static const artFade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00000000), Color(0x00000000), Color(0x990E0E0E)],
    stops: [0, 0.5, 1],
  );
}

/// The app theme. In screens: `Theme.of(context).textTheme.titleLarge` and so on, and [AoneColors].
class AppTheme {
  AppTheme._();

  static final dark = ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: AoneColors.bg,
    colorScheme: const ColorScheme.dark(
      surface: AoneColors.bg,
      onSurface: AoneColors.text,
      onSurfaceVariant: AoneColors.dim,
      surfaceContainer: AoneColors.card,
      surfaceContainerHigh: AoneColors.raised,
      surfaceContainerHighest: AoneColors.raised,
      primary: Colors.white, // main buttons: white with black text
      onPrimary: Colors.black,
      outline: AoneColors.rail,
      secondaryContainer: AoneColors.raised,
      onSecondaryContainer: AoneColors.text,
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w700,
          fontVariations: [FontVariation('wght', 700)],
          fontSize: 24,
          height: 30 / 24,
          letterSpacing: -0.6),
      titleLarge: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w600,
          fontVariations: [FontVariation('wght', 600)],
          fontSize: 22,
          height: 28 / 22,
          letterSpacing: 0),
      titleMedium: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w600,
          fontVariations: [FontVariation('wght', 600)],
          fontSize: 18,
          height: 24 / 18,
          letterSpacing: 0),
      bodyLarge: TextStyle(
          fontWeight: FontWeight.w500,
          fontVariations: [FontVariation('wght', 500)],
          fontSize: 15,
          height: 20 / 15,
          letterSpacing: 0),
      bodyMedium: TextStyle(
          fontWeight: FontWeight.w400,
          fontVariations: [FontVariation('wght', 400)],
          fontSize: 13,
          height: 18 / 13,
          letterSpacing: 0),
      labelLarge: TextStyle(
          fontWeight: FontWeight.w600,
          fontVariations: [FontVariation('wght', 600)],
          fontSize: 14,
          height: 18 / 14,
          letterSpacing: 0),
      labelMedium: TextStyle(
          fontWeight: FontWeight.w600,
          fontVariations: [FontVariation('wght', 600)],
          fontSize: 11,
          height: 14 / 11,
          letterSpacing: 0.55),
      labelSmall: TextStyle(
          fontWeight: FontWeight.w500,
          fontVariations: [FontVariation('wght', 500)],
          fontSize: 10,
          height: 12 / 10,
          letterSpacing: 0.4),
    ),
  );
}
