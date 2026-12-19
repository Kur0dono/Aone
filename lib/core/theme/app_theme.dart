import 'package:material_ui/material_ui.dart';

/// App-wide theme. Colors, text styles and gradients from the Figma file go here.
class AppTheme {
  AppTheme._();

  static ThemeData get dark => ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.white,
          brightness: Brightness.dark,
        ),
      );
}
