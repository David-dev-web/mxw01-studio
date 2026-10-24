import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mxw01_studio/main.dart';

void main() {
  testWidgets('App renders MXW01 Studio title', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MXW01StudioApp()),
    );
    // Verify that the app title appears somewhere in the widget tree.
    expect(find.text('MXW01 Studio'), findsOneWidget);
  });
}
