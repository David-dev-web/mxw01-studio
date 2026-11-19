import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mxw01_studio/core/utils/image_processor.dart';

void main() {
  test('scales proportionally and produces a preview matching print bytes', () {
    final source = img.Image(width: 192, height: 32, numChannels: 3);
    img.fill(source, color: img.ColorUint8.rgb(255, 255, 255));
    final prepared = ImageProcessor.prepare(
      Uint8List.fromList(img.encodePng(source)),
    );

    expect(prepared, isNotNull);
    expect(prepared!.width, 384);
    expect(prepared.height, 64);
    expect(prepared.data, hasLength(64 * 48));

    final preview = img.decodeImage(prepared.previewPng)!;
    expect(preview.width, prepared.width);
    expect(preview.height, prepared.height);
  });

  test('threshold is shared by the monochrome preview and packed data', () {
    final source = img.Image(width: 384, height: 1, numChannels: 3);
    img.fill(source, color: img.ColorUint8.rgb(255, 255, 255));
    source.setPixel(0, 0, img.ColorUint8.rgb(127, 127, 127));
    source.setPixel(1, 0, img.ColorUint8.rgb(128, 128, 128));

    final prepared = ImageProcessor.prepare(
      Uint8List.fromList(img.encodePng(source)),
      threshold: 128,
    )!;
    final preview = img.decodeImage(prepared.previewPng)!;

    expect(prepared.data[0] & 0x01, 0x01);
    expect(prepared.data[0] & 0x02, 0x00);
    expect(preview.getPixel(0, 0).r.toInt(), 0);
    expect(preview.getPixel(1, 0).r.toInt(), 255);
  });

  test('brightness and contrast settings change the prepared pixels', () {
    final source = img.Image(width: 384, height: 1, numChannels: 3);
    img.fill(source, color: img.ColorUint8.rgb(128, 128, 128));
    final sourceBytes = Uint8List.fromList(img.encodePng(source));

    final darker = ImageProcessor.prepare(sourceBytes, brightness: -100)!;
    final brighter = ImageProcessor.prepare(sourceBytes, brightness: 100)!;
    final flatContrast = ImageProcessor.prepare(sourceBytes, contrast: 0)!;

    expect(darker.data[0] & 0x01, 0x01);
    expect(brighter.data[0] & 0x01, 0x00);
    expect(flatContrast.data[0] & 0x01, 0x00);
  });

  test('Floyd-Steinberg dithering emits mixed black and white pixels', () {
    final source = img.Image(width: 384, height: 1, numChannels: 3);
    img.fill(source, color: img.ColorUint8.rgb(128, 128, 128));

    final prepared = ImageProcessor.prepare(
      Uint8List.fromList(img.encodePng(source)),
      dither: true,
    )!;
    final preview = img.decodeImage(prepared.previewPng)!;
    var blackCount = 0;
    for (var x = 0; x < prepared.width; x++) {
      final byte = prepared.data[x ~/ 8];
      final isBlack = byte & (1 << (x % 8)) != 0;
      final previewIsBlack = preview.getPixel(x, 0).r.toInt() == 0;
      expect(previewIsBlack, isBlack);
      if (isBlack) blackCount++;
    }
    expect(blackCount, greaterThan(0));
    expect(blackCount, lessThan(prepared.width));
  });

  test(
    'Atkinson and ordered dithering keep preview and print data aligned',
    () {
      final source = img.Image(width: 384, height: 8, numChannels: 3);
      img.fill(source, color: img.ColorUint8.rgb(128, 128, 128));
      final bytes = Uint8List.fromList(img.encodePng(source));

      for (final mode in [DitherMode.atkinson, DitherMode.ordered]) {
        final prepared = ImageProcessor.prepare(
          bytes,
          dither: true,
          ditherMode: mode,
        )!;
        final preview = img.decodeImage(prepared.previewPng)!;
        for (var y = 0; y < prepared.height; y++) {
          for (var x = 0; x < prepared.width; x++) {
            final packedBlack =
                prepared.data[y * 48 + x ~/ 8] & (1 << (x % 8)) != 0;
            expect(preview.getPixel(x, y).r.toInt() == 0, packedBlack);
          }
        }
      }
    },
  );

  test('inversion and rotation are applied to the prepared print image', () {
    final source = img.Image(width: 2, height: 1, numChannels: 3);
    img.fill(source, color: img.ColorUint8.rgb(255, 255, 255));
    final bytes = Uint8List.fromList(img.encodePng(source));

    final normal = ImageProcessor.prepare(bytes)!;
    final inverted = ImageProcessor.prepare(bytes, invert: true)!;
    final rotated = ImageProcessor.prepare(bytes, quarterTurns: 1)!;

    expect(normal.data.first & 1, 0);
    expect(inverted.data.first & 1, 1);
    expect(normal.height, 192);
    expect(rotated.height, 768);
    expect(rotated.data, hasLength(rotated.height * 48));
  });

  test(
    'background processing returns the same preview and print bytes',
    () async {
      final source = img.Image(width: 384, height: 3, numChannels: 3);
      img.fill(source, color: img.ColorUint8.rgb(255, 255, 255));
      img.fillRect(
        source,
        x1: 20,
        y1: 0,
        x2: 120,
        y2: 2,
        color: img.ColorUint8.rgb(110, 110, 110),
      );
      final bytes = Uint8List.fromList(img.encodePng(source));
      final synchronous = ImageProcessor.prepare(
        bytes,
        brightness: -8,
        contrast: 115,
        threshold: 132,
        dither: true,
      )!;
      final asynchronous = await ImageProcessor.prepareAsync(
        bytes,
        brightness: -8,
        contrast: 115,
        threshold: 132,
        dither: true,
      );

      expect(asynchronous!.data, synchronous.data);
      expect(asynchronous.previewPng, synchronous.previewPng);
    },
  );

  test('rejects an image whose print height would exhaust memory', () {
    final narrowSource = img.Image(width: 1, height: 100, numChannels: 3);
    img.fill(narrowSource, color: img.ColorUint8.rgb(255, 255, 255));

    expect(
      () => ImageProcessor.prepare(
        Uint8List.fromList(img.encodePng(narrowSource)),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });
}
