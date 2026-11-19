import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mxw01_studio/providers/local_studio_provider.dart';
import 'package:mxw01_studio/ui/screens/studio/qr_design_editor.dart';
import 'package:mxw01_studio/ui/screens/studio/studio_editor.dart';
import 'package:mxw01_studio/ui/screens/studio/studio_library_panel.dart';
import 'package:mxw01_studio/ui/screens/studio/text_design_editor.dart';
import 'package:mxw01_studio/services/local_studio_store.dart';

class _MemoryStudioStore extends LocalStudioStore {
  @override
  Future<List<PrintHistoryEntry>> loadHistory() async => [];

  @override
  Future<List<StudioTemplate>> loadTemplates() async => [];
}

void main() {
  testWidgets(
    'opening Meine Vorlagen does not assert on empty tool selection',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStudioStoreProvider.overrideWithValue(_MemoryStudioStore()),
          ],
          child: const MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: StudioEditor())),
          ),
        ),
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'Vorlagen'));
      await tester.pump();

      expect(find.byType(StudioLibraryPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('text and QR editors render on a narrow phone viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
              child: SingleChildScrollView(child: StudioEditor()),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(find.byType(TextDesignEditor), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'MXW01');
    await tester.tap(find.byTooltip('Text auf der Druckfläche hinzufügen'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('QR-Code').first);
    await tester.pumpAndSettle();
    expect(find.byType(QrDesignEditor), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'https://example.org');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('an incomplete Wi-Fi QR code cannot be exported', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: StudioEditor())),
        ),
      ),
    );
    await tester.tap(find.text('QR-Code').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('WLAN'));
    await tester.pumpAndSettle();

    final printButton = find.widgetWithText(FilledButton, 'QR-Code drucken');
    expect(tester.widget<FilledButton>(printButton).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
