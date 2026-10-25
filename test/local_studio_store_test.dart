import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mxw01_studio/services/local_studio_store.dart';

void main() {
  late Directory root;
  late LocalStudioStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('mxw01-studio-test-');
    store = LocalStudioStore(rootDirectory: root);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'history stores print bytes and metadata without the source image',
    () async {
      final printBytes = Uint8List.fromList([0x01, 0x80, 0x55]);
      await store.addHistory(
        title: 'Textdesign',
        imageData: printBytes,
        imageHeight: 1,
        success: true,
        durationMilliseconds: 240,
        settings: const {'threshold': 128, 'ditherMode': 'threshold'},
      );

      final entries = await store.loadHistory();
      expect(entries, hasLength(1));
      expect(entries.single.title, 'Textdesign');
      expect(entries.single.success, isTrue);
      expect(entries.single.durationMilliseconds, 240);
      expect(entries.single.settings['threshold'], 128);
      expect(await store.loadPrintData(entries.single), printBytes);

      final favorite = entries.single.copyWith(favorite: true);
      await store.updateHistoryEntry(favorite);
      expect((await store.loadHistory()).single.favorite, isTrue);
      await store.removeHistoryEntry(favorite);
      expect(await store.loadHistory(), isEmpty);
    },
  );

  test('saved templates are local and can be removed', () async {
    final png = Uint8List.fromList([137, 80, 78, 71]);
    await store.saveTemplate(title: 'Etikett', pngBytes: png);
    final templates = await store.loadTemplates();
    expect(templates.single.title, 'Etikett');
    expect(await store.loadTemplateImage(templates.single), png);
    await store.removeTemplate(templates.single);
    expect(await store.loadTemplates(), isEmpty);
  });

  test('gallery favorite ids persist locally', () async {
    await store.setGalleryFavorite('sample-notes-lined', true);
    expect(await store.loadGalleryFavorites(), {'sample-notes-lined'});
    await store.setGalleryFavorite('sample-notes-lined', false);
    expect(await store.loadGalleryFavorites(), isEmpty);
  });
}
