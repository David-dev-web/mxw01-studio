import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../services/template_gallery_repository.dart';

class TemplateArtworkRenderer {
  const TemplateArtworkRenderer._();

  static const int width = 384;
  static const int height = 280;

  /// Renders a fixed, app-owned layout. A QR card requires user input and is
  /// deliberately routed to the QR editor instead of printing a fake QR code.
  static Future<Uint8List?> render(TemplateArtwork artwork) async {
    if (artwork == TemplateArtwork.qrCard) return null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(Colors.white, BlendMode.src);
    final border = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRect(const Rect.fromLTWH(3, 3, width - 6, height - 6), border);

    void drawText(
      String text,
      Offset offset, {
      double size = 24,
      bool bold = false,
    }) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: Colors.black,
            fontSize: size,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: width - offset.dx - 16);
      painter.paint(canvas, offset);
      painter.dispose();
    }

    switch (artwork) {
      case TemplateArtwork.note:
        drawText('NOTIZ', const Offset(18, 16), size: 32, bold: true);
        for (var y = 80.0; y < height - 20; y += 36) {
          canvas.drawLine(
            Offset(18, y),
            Offset(width - 18, y),
            Paint()
              ..color = const Color(0xff999999)
              ..strokeWidth = 1.5,
          );
        }
      case TemplateArtwork.label:
        drawText('ETIKETT', const Offset(22, 24), size: 25, bold: true);
        canvas.drawLine(
          const Offset(20, 68),
          const Offset(width - 20, 68),
          border,
        );
        drawText('Name', const Offset(20, 94), size: 18);
        drawText('Inhalt', const Offset(20, 146), size: 18);
        drawText('Datum', const Offset(20, 198), size: 18);
      case TemplateArtwork.checklist:
        drawText('TO-DO', const Offset(18, 16), size: 32, bold: true);
        for (var row = 0; row < 5; row++) {
          final top = 78.0 + row * 38;
          canvas.drawRect(
            Rect.fromLTWH(20, top, 20, 20),
            Paint()
              ..color = Colors.black
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
          canvas.drawLine(
            Offset(54, top + 17),
            Offset(width - 22, top + 17),
            Paint()
              ..color = Colors.black
              ..strokeWidth = 1.5,
          );
        }
      case TemplateArtwork.giftTag:
        final tag = Path()
          ..moveTo(50, 38)
          ..lineTo(width - 50, 38)
          ..lineTo(width - 50, 220)
          ..lineTo(width / 2, height - 14)
          ..lineTo(50, 220)
          ..close();
        canvas.drawPath(tag, border);
        canvas.drawCircle(const Offset(width / 2, 62), 8, border);
        drawText('FÜR', const Offset(28, 112), size: 21, bold: true);
        canvas.drawLine(
          const Offset(82, 132),
          const Offset(width - 80, 132),
          border,
        );
        drawText('VON', const Offset(28, 166), size: 21, bold: true);
        canvas.drawLine(
          const Offset(82, 186),
          const Offset(width - 80, 186),
          border,
        );
      case TemplateArtwork.qrCard:
        return null;
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data == null
          ? null
          : Uint8List.fromList(
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            );
    } finally {
      image.dispose();
    }
  }
}

class TemplateArtworkPreview extends StatelessWidget {
  const TemplateArtworkPreview({super.key, required this.artwork});

  final TemplateArtwork artwork;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 384 / 180,
    child: ColoredBox(
      color: Colors.white,
      child: artwork == TemplateArtwork.qrCard
          ? const Center(child: Icon(Icons.qr_code_2, size: 64))
          : CustomPaint(painter: _TemplatePreviewPainter(artwork)),
    ),
  );
}

class _TemplatePreviewPainter extends CustomPainter {
  const _TemplatePreviewPainter(this.artwork);

  final TemplateArtwork artwork;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / TemplateArtworkRenderer.width;
    final scaleY = size.height / TemplateArtworkRenderer.height;
    canvas.save();
    canvas.scale(scaleX, scaleY);
    final border = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRect(const Rect.fromLTWH(3, 3, 378, 274), border);
    switch (artwork) {
      case TemplateArtwork.note:
        for (var y = 80.0; y <= 224; y += 36) {
          canvas.drawLine(
            Offset(18, y),
            Offset(366, y),
            Paint()
              ..color = const Color(0xff999999)
              ..strokeWidth = 2,
          );
        }
      case TemplateArtwork.label:
        canvas.drawLine(const Offset(20, 68), const Offset(364, 68), border);
        for (final y in [112.0, 164.0, 216.0]) {
          canvas.drawLine(
            Offset(20, y),
            Offset(364, y),
            Paint()..color = const Color(0xff777777),
          );
        }
      case TemplateArtwork.checklist:
        for (var row = 0; row < 4; row++) {
          final top = 82.0 + row * 44;
          canvas.drawRect(Rect.fromLTWH(20, top, 22, 22), border);
          canvas.drawLine(Offset(58, top + 18), Offset(360, top + 18), border);
        }
      case TemplateArtwork.giftTag:
        final path = Path()
          ..moveTo(50, 38)
          ..lineTo(334, 38)
          ..lineTo(334, 220)
          ..lineTo(192, 266)
          ..lineTo(50, 220)
          ..close();
        canvas.drawPath(path, border);
        canvas.drawCircle(const Offset(192, 62), 8, border);
      case TemplateArtwork.qrCard:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TemplatePreviewPainter oldDelegate) =>
      oldDelegate.artwork != artwork;
}
