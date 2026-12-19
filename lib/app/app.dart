import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../features/home/screens/home_screen.dart';

class AoneApp extends StatelessWidget {
  const AoneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aone',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const HomeScreen(),
    );
  }
}
