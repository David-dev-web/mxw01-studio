import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mxw01_studio/providers/app_navigation_provider.dart';
import 'package:mxw01_studio/ui/widgets/floating_glass_navigation.dart';

void main() {
  const indicator = ValueKey('navigation-indicator');

  testWidgets('dragging snaps to all four tabs and tab taps still work', (
    tester,
  ) async {
    _setTestViewport(tester);
    await tester.pumpWidget(const _NavigationHarness());
    await tester.pumpAndSettle();

    final initialRect = tester.getRect(find.byKey(indicator));
    for (final tab in AppTab.values) {
      final rect = tester.getRect(find.byKey(indicator));
      final deltaX = (tab.index - _selectedFrom(tester).index) * rect.width;
      if (deltaX != 0) {
        await tester.dragFrom(rect.center, Offset(deltaX, 0));
        await tester.pumpAndSettle();
      }

      expect(find.text('selected: ${tab.name}'), findsOneWidget);
      _expectIndicatorLeft(
        tester,
        initialRect.left + initialRect.width * tab.index,
      );
    }

    await tester.tap(find.text('Studio'));
    await tester.pumpAndSettle();
    expect(find.text('selected: studio'), findsOneWidget);
    _resetTestViewport(tester);
  });

  testWidgets('dragging beyond either end clamps to the nearest end tab', (
    tester,
  ) async {
    _setTestViewport(tester);
    await tester.pumpWidget(const _NavigationHarness());
    await tester.pumpAndSettle();

    var rect = tester.getRect(find.byKey(indicator));
    await tester.dragFrom(rect.center, Offset(-rect.width * 3, 0));
    await tester.pumpAndSettle();
    expect(find.text('selected: overview'), findsOneWidget);
    _expectIndicatorLeft(tester, rect.left);

    rect = tester.getRect(find.byKey(indicator));
    await tester.dragFrom(rect.center, Offset(rect.width * 8, 0));
    await tester.pumpAndSettle();
    expect(find.text('selected: settings'), findsOneWidget);
    _expectIndicatorLeft(tester, rect.left + rect.width * 3);
    _resetTestViewport(tester);
  });

  testWidgets('the pill snaps to the nearest side of a tab midpoint', (
    tester,
  ) async {
    _setTestViewport(tester);
    await tester.pumpWidget(const _NavigationHarness());
    await tester.pumpAndSettle();

    var rect = tester.getRect(find.byKey(indicator));
    await tester.dragFrom(rect.center, Offset(rect.width * 0.49, 0));
    await tester.pumpAndSettle();
    expect(find.text('selected: overview'), findsOneWidget);

    rect = tester.getRect(find.byKey(indicator));
    await tester.dragFrom(rect.center, Offset(rect.width * 0.51, 0));
    await tester.pumpAndSettle();
    expect(find.text('selected: studio'), findsOneWidget);

    rect = tester.getRect(find.byKey(indicator));
    await tester.dragFrom(rect.center, Offset(-rect.width * 0.49, 0));
    await tester.pumpAndSettle();
    expect(find.text('selected: studio'), findsOneWidget);

    rect = tester.getRect(find.byKey(indicator));
    await tester.dragFrom(rect.center, Offset(-rect.width * 0.51, 0));
    await tester.pumpAndSettle();
    expect(find.text('selected: overview'), findsOneWidget);
    _resetTestViewport(tester);
  });

  testWidgets('the navigation drag recognizer leaves studio scrolling intact', (
    tester,
  ) async {
    _setTestViewport(tester);
    await tester.pumpWidget(const _NavigationHarness());
    await tester.pumpAndSettle();

    final scrollContent = find.byKey(const ValueKey('scrolled-content'));
    await tester.dragFrom(
      tester.getCenter(scrollContent),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();

    expect(scrollContent, findsOneWidget);
    expect(
      tester
              .state<_NavigationHarnessState>(find.byType(_NavigationHarness))
              .scrollController
              .offset >
          0,
      true,
    );
    _resetTestViewport(tester);
  });

  testWidgets('the pill follows the pointer continuously until release', (
    tester,
  ) async {
    _setTestViewport(tester);
    await tester.pumpWidget(const _NavigationHarness());
    await tester.pumpAndSettle();

    final initialRect = tester.getRect(find.byKey(indicator));
    final gesture = await tester.startGesture(initialRect.center);
    await gesture.moveBy(Offset(initialRect.width * 0.65, 0));
    await tester.pump();

    _expectIndicatorLeft(tester, initialRect.left + initialRect.width * 0.65);
    expect(find.text('selected: overview'), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('selected: studio'), findsOneWidget);
    _resetTestViewport(tester);
  });
}

void _setTestViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1;
}

void _resetTestViewport(WidgetTester tester) {
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
}

void _expectIndicatorLeft(WidgetTester tester, double expected) {
  final actual = tester
      .getRect(find.byKey(const ValueKey('navigation-indicator')))
      .left;
  expect((actual - expected).abs() < 1, true);
}

AppTab _selectedFrom(WidgetTester tester) {
  for (final tab in AppTab.values) {
    if (find.text('selected: ${tab.name}').evaluate().isNotEmpty) return tab;
  }
  throw StateError('No selected tab is shown in the test harness.');
}

class _NavigationHarness extends StatefulWidget {
  const _NavigationHarness();

  @override
  State<_NavigationHarness> createState() => _NavigationHarnessState();
}

class _NavigationHarnessState extends State<_NavigationHarness> {
  AppTab _selected = AppTab.overview;
  final ScrollController scrollController = ScrollController();

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                controller: scrollController,
                child: Column(
                  children: [
                    const SizedBox(height: 400),
                    const Text(
                      'Scrollable content',
                      key: ValueKey('scrolled-content'),
                    ),
                    const SizedBox(height: 800),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('selected: ${_selected.name}'),
                  FloatingGlassNavigation(
                    selected: _selected,
                    onSelected: (tab) => setState(() => _selected = tab),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
