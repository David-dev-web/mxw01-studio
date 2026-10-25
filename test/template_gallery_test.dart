import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mxw01_studio/providers/local_studio_provider.dart';
import 'package:mxw01_studio/services/local_studio_store.dart';
import 'package:mxw01_studio/services/template_gallery_repository.dart';
import 'package:mxw01_studio/ui/screens/studio/studio_editor.dart';
import 'package:mxw01_studio/ui/screens/studio/template_artwork_renderer.dart';

class _StaticCatalogSource implements TemplateCatalogSource {
  const _StaticCatalogSource(this.rows);

  final List<Map<String, Object?>> rows;

  @override
  Future<List<Map<String, Object?>>> fetchTemplates() async => rows;
}

class _FailingCatalogSource implements TemplateCatalogSource {
  const _FailingCatalogSource();

  @override
  Future<List<Map<String, Object?>>> fetchTemplates() async =>
      throw StateError('offline');
}

class _TestStudioStore extends LocalStudioStore {
  final Set<String> favorites = {};

  @override
  Future<List<PrintHistoryEntry>> loadHistory() async => [];

  @override
  Future<List<StudioTemplate>> loadTemplates() async => [];

  @override
  Future<Set<String>> loadGalleryFavorites() async => favorites;

  @override
  Future<void> setGalleryFavorite(String templateId, bool favorite) async {
    if (favorite) {
      favorites.add(templateId);
    } else {
      favorites.remove(templateId);
    }
  }
}

void main() {
  test('offline catalog contains all requested categories', () async {
    final result = await const TemplateGalleryRepository().loadCatalog();
    expect(result.origin, TemplateCatalogOrigin.offlineSamples);
    expect(
      result.templates.map((template) => template.category).toSet(),
      TemplateCategory.values.toSet(),
    );
  });

  test('invalid remote metadata falls back to local sample data', () async {
    final repository = TemplateGalleryRepository(
      remoteSource: _StaticCatalogSource([
        {
          'id': 'unsafe-template',
          'title': 'Bad template',
          'description': 'Not a supported payload',
          'category': 'notes',
          'artwork': 'note',
          'script': 'run arbitrary code',
        },
      ]),
    );

    final result = await repository.loadCatalog();
    expect(result.origin, TemplateCatalogOrigin.offlineSamples);
    expect(result.templates, hasLength(5));
  });

  test(
    'a compatible catalog source can supply validated remote metadata',
    () async {
      final row = Map<String, Object?>.of(
        LocalSampleTemplateSource.samples.first,
      );
      row['id'] = 'remote-notes-v1';
      final result = await TemplateGalleryRepository(
        remoteSource: _StaticCatalogSource([row]),
      ).loadCatalog();
      expect(result.origin, TemplateCatalogOrigin.remote);
      expect(result.templates.single.id, 'remote-notes-v1');
    },
  );

  test('template metadata rejects markup and unknown executable fields', () {
    final sample = Map<String, Object?>.of(
      LocalSampleTemplateSource.samples[0],
    );
    expect(
      () => GalleryTemplate.fromJson({...sample, 'script': 'alert(1)'}),
      throwsFormatException,
    );
    expect(
      () =>
          GalleryTemplate.fromJson({...sample, 'title': '<script>x</script>'}),
      throwsFormatException,
    );
  });

  test('static PNG assets become 384-pixel printer data', () {
    final source = img.Image(width: 24, height: 18, numChannels: 3);
    img.fill(source, color: img.ColorUint8.rgb(255, 255, 255));
    img.fillRect(
      source,
      x1: 4,
      y1: 4,
      x2: 19,
      y2: 13,
      color: img.ColorUint8.rgb(0, 0, 0),
    );
    final prepared = TemplateAssetValidator.prepareRaster(
      Uint8List.fromList(img.encodePng(source)),
    );
    expect(prepared.width, 384);
    expect(prepared.height, 288);
    expect(prepared.printData, hasLength(prepared.height * 48));
    expect(img.decodePng(prepared.previewPng)!.width, 384);
  });

  testWidgets(
    'gallery discover view has previews, search, and offline fallback',
    (tester) async {
      final store = _TestStudioStore();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStudioStoreProvider.overrideWithValue(store),
            templateGalleryRepositoryProvider.overrideWithValue(
              const TemplateGalleryRepository(
                remoteSource: _FailingCatalogSource(),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: StudioEditor())),
          ),
        ),
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'Vorlagen'));
      await tester.pump();
      await tester.tap(find.text('Entdecken').first);
      await tester.pumpAndSettle();

      expect(
        find.text('Offline-Katalog mit lokalen Beispielen'),
        findsOneWidget,
      );
      expect(find.text('Geschenkanhänger'), findsWidgets);
      expect(find.text('Vorlagen suchen'), findsOneWidget);
      expect(find.byType(TemplateArtworkPreview), findsWidgets);
      await tester.tap(find.widgetWithText(FilterChip, 'Notizen'));
      await tester.pumpAndSettle();
      expect(find.byType(TemplateArtworkPreview), findsOneWidget);
      final favoriteButton = find.byTooltip('Als Favorit markieren').first;
      await tester.ensureVisible(favoriteButton);
      await tester.pumpAndSettle();
      await tester.tap(favoriteButton);
      await tester.pumpAndSettle();
      expect(store.favorites, hasLength(1));
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'nicht vorhanden');
      await tester.pumpAndSettle();
      expect(find.text('Keine passenden Vorlagen gefunden.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
