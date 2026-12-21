import 'package:aone/core/theme/app_theme.dart';
import 'package:aone/core/widgets/glows.dart';
import 'package:aone/core/widgets/page_glow.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final t = AppTheme.dark.textTheme;

  test('text styles match the Kotlin app', () {
    expect(t.titleLarge!.fontFamily, 'PlusJakartaSans');
    expect(t.titleLarge!.fontSize, 22);
    expect(t.titleMedium!.fontSize, 18);
    expect(t.bodyLarge!.fontFamily, 'Inter');
    expect(t.bodyLarge!.fontSize, 15);
    expect(t.bodyMedium!.fontSize, 13);
    expect(t.labelSmall!.letterSpacing, 0.4);
    // Flutter's defaults add letter spacing the design doesn't have
    for (final s in [t.titleLarge, t.titleMedium, t.bodyLarge, t.bodyMedium, t.labelLarge]) {
      expect(s!.letterSpacing, 0);
    }
  });

  test('colors match the Kotlin app', () {
    final c = AppTheme.dark.colorScheme;
    expect(AppTheme.dark.scaffoldBackgroundColor, AoneColors.bg);
    expect(t.bodyLarge!.color, AoneColors.text);
    expect(c.primary, Colors.white);
    expect(c.onPrimary, Colors.black);
    expect(c.onSurfaceVariant, AoneColors.dim);
  });

  testWidgets('page glow and glow blobs draw behind content', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(
        body: Stack(children: [
          PageGlow(),
          Glows([Glow(Color(0x40353535), 260, 30), Glow(Color(0x33454B4B), 210, 420, x: 50, opacity: 0.5)],
              child: Text('content')),
        ]),
      ),
    ));
    expect(find.text('content'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
