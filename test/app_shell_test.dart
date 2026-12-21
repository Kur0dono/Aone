import 'package:aone/app/app_shell.dart';
import 'package:aone/core/theme/app_theme.dart';
import 'package:aone/features/home/screens/home_screen.dart';
import 'package:aone/features/search/screens/search_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpShell(WidgetTester tester) => tester.pumpWidget(
        ProviderScope(child: MaterialApp(theme: AppTheme.dark, home: const AppShell())),
      );

  // finders skip hidden (offstage) tabs, so these mean "on screen"
  Finder tab(String label) => find.descendant(of: find.byType(InkWell), matching: find.text(label));

  testWidgets('starts on Home with the three tabs', (tester) async {
    await pumpShell(tester);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(SearchScreen), findsNothing);
    for (final label in ['Home', 'Search', 'Library']) {
      expect(tab(label), findsOneWidget);
    }
  });

  testWidgets('tabs slide (both visible mid-way), then only the new tab shows', (tester) async {
    await pumpShell(tester);

    await tester.tap(tab('Search'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 110));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(SearchScreen), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(SearchScreen), findsOneWidget);
  });

  testWidgets('a tab keeps its state while you are on another tab', (tester) async {
    await pumpShell(tester);
    await tester.tap(tab('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'daft punk');

    await tester.tap(tab('Library'));
    await tester.pumpAndSettle();
    await tester.tap(tab('Search'));
    await tester.pumpAndSettle();

    expect(find.text('daft punk'), findsOneWidget);
  });

  testWidgets('Back on another tab goes to Home instead of leaving the app', (tester) async {
    await pumpShell(tester);
    await tester.tap(tab('Library'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
