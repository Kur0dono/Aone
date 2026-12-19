import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aone/app/app.dart';

void main() {
  testWidgets('App starts on the home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: AoneApp()));

    expect(find.text('Aone'), findsOneWidget);
  });
}
