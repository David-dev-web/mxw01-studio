import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../constants/ble_constants.dart';

class PreparedPrintImage {
  const PreparedPrintImage({
    required this.width,
    required this.height,
    required this.data,
    required this.previewPng,
  });

  final int width;
  final int height;
  final Uint8List data;
  final Uint8List previewPng;
}

class _ImageProcessRequest {
  const _ImageProcessRequest({
    required this.bytes,
    required this.brightness,
    required this.contrast,
    required this.threshold,
    required this.dither,
  });

  final Uint8List bytes;
  final int brightness;
  final int contrast;
  final int threshold;
  final bool dither;
}

PreparedPrintImage? _processImageInBackground(_ImageProcessRequest request) =>
    ImageProcessor.prepare(
      request.bytes,
      brightness: request.brightness,
      contrast: request.contrast,
      threshold: request.threshold,
      dither: request.dither,
    );

/// Converts arbitrary images into the 1-bit bitmap format the MXW01 expects.
///
/// Logic is ported directly from [prepare_image_for_print] and [process_image]
/// in MXW01print.py.
class ImageProcessor {
  const ImageProcessor._();

  static const int testPatternHeight = 64;

  /// Builds a small 384 x 64 black-and-white target and runs it through the
  /// same image conversion path used for imported images.
  static Uint8List createTestPattern() {
    final converted = prepareForPrint(createTestPatternPreview());
    if (converted == null) {
      throw StateError(
        'Das interne Testmuster konnte nicht verarbeitet werden.',
      );
    }
    return converted;
  }

  /// Encoded preview of the same compact 384 x 64 test target.
  static Uint8List createTestPatternPreview() {
    final pattern = img.Image(
      width: BleConstants.printerWidthPixels,
      height: testPatternHeight,
      numChannels: 3,
    );
    img.fill(pattern, color: img.ColorUint8.rgb(255, 255, 255));
    final black = img.ColorUint8.rgb(0, 0, 0);

    // Two-pixel border.
    img.drawRect(
      pattern,
      x1: 0,
      y1: 0,
      x2: BleConstants.printerWidthPixels - 1,
      y2: testPatternHeight - 1,
      color: black,
      thickness: 2,
    );

    // Unequal bars make orientation and density easy to recognize.
    img.fillRect(pattern, x1: 16, y1: 8, x2: 71, y2: 20, color: black);
    img.fillRect(pattern, x1: 80, y1: 8, x2: 151, y2: 20, color: black);
    img.fillRect(pattern, x1: 160, y1: 8, x2: 191, y2: 20, color: black);

    // Four-by-sixteen checkerboard with eight-pixel cells.
    for (var row = 0; row < 4; row++) {
      for (var column = 0; column < 16; column++) {
        if ((row + column).isEven) {
          final x = 16 + column * 8;
          final y = 28 + row * 8;
          img.fillRect(
            pattern,
            x1: x,
            y1: y,
            x2: x + 7,
            y2: y + 7,
            color: black,
          );
        }
      }
    }

    img.fillRect(pattern, x1: 168, y1: 30, x2: 367, y2: 37, color: black);
    img.fillRect(pattern, x1: 168, y1: 44, x2: 287, y2: 51, color: black);
    img.fillRect(pattern, x1: 304, y1: 44, x2: 367, y2: 51, color: black);

    return Uint8List.fromList(img.encodePng(pattern));
  }

  /// Scales [sourceBytes] proportionally to the printer width and converts
  /// it to 1-bit black-and-white bytes for the existing print service.
  ///
  /// Returns `null` if the image cannot be decoded.
  static Uint8List? prepareForPrint(Uint8List sourceBytes) {
    return prepare(sourceBytes)?.data;
  }

  /// Processes an image into matching monochrome preview and printer bytes.
  /// The source is proportionally resized to the printer's full width.
  static PreparedPrintImage? prepare(
    Uint8List sourceBytes, {
    int brightness = 0,
    int contrast = 100,
    int threshold = 128,
    bool dither = false,
  }) {
    final decoded = img.decodeImage(sourceBytes);
    if (decoded == null) return null;

    final targetWidth = BleConstants.printerWidthPixels;
    final calculatedHeight = (decoded.height * targetWidth / decoded.width)
        .round();
    if (calculatedHeight > 65535) {
      throw ArgumentError('Das Bild ist für den MXW01 zu hoch.');
    }
    final targetHeight = calculatedHeight.clamp(1, 65535).toInt();
    final resized = img.copyResize(
      decoded,
      width: targetWidth,
      height: targetHeight,
    );

    final height = targetHeight;
    final result = Uint8List(height * (targetWidth ~/ 8));
    final preview = img.Image(
      width: targetWidth,
      height: height,
      numChannels: 3,
    );
    final black = img.ColorUint8.rgb(0, 0, 0);
    final white = img.ColorUint8.rgb(255, 255, 255);
    var incomingError = Float64List(targetWidth);

    for (var y = 0; y < height; y++) {
      final nextError = Float64List(targetWidth);
      for (var x = 0; x < targetWidth; x++) {
        final pixel = resized.getPixel(x, y);
        final alpha = pixel.a.toDouble() / 255;
        final red = pixel.r.toDouble() * alpha + 255 * (1 - alpha);
        final green = pixel.g.toDouble() * alpha + 255 * (1 - alpha);
        final blue = pixel.b.toDouble() * alpha + 255 * (1 - alpha);
        // Quantize to the same 8-bit grayscale values as Pillow's `L` mode
        // before applying the threshold. Without this rounding, neutral gray
        // 128 can evaluate to 127.999999... and incorrectly become black.
        final luminance = (0.299 * red + 0.587 * green + 0.114 * blue)
            .roundToDouble();
        final adjusted =
            (((luminance + brightness - 128) * contrast / 100) + 128)
                .clamp(0, 255)
                .toDouble();
        final level = (adjusted + incomingError[x]).clamp(0, 255).toDouble();
        final isBlack = level < threshold;
        preview.setPixel(x, y, isBlack ? black : white);

        if (isBlack) {
          final byteIndex = y * (targetWidth ~/ 8) + x ~/ 8;
          result[byteIndex] |= 1 << (x % 8);
        }

        if (dither) {
          final quantized = isBlack ? 0.0 : 255.0;
          final error = level - quantized;
          if (x + 1 < targetWidth) incomingError[x + 1] += error * 7 / 16;
          if (y + 1 < height) {
            if (x > 0) nextError[x - 1] += error * 3 / 16;
            nextError[x] += error * 5 / 16;
            if (x + 1 < targetWidth) nextError[x + 1] += error / 16;
          }
        }
      }
      incomingError = nextError;
    }

    return PreparedPrintImage(
      width: targetWidth,
      height: height,
      data: result,
      previewPng: Uint8List.fromList(img.encodePng(preview)),
    );
  }

  /// Runs the same CPU-heavy processing away from the UI isolate.
  static Future<PreparedPrintImage?> prepareAsync(
    Uint8List sourceBytes, {
    int brightness = 0,
    int contrast = 100,
    int threshold = 128,
    bool dither = false,
  }) {
    return compute(
      _processImageInBackground,
      _ImageProcessRequest(
        bytes: sourceBytes,
        brightness: brightness,
        contrast: contrast,
        threshold: threshold,
        dither: dither,
      ),
      debugLabel: 'MXW01 image processing',
    );
  }
}
