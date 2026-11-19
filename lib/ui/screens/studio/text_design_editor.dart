import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class TextDesignEditor extends StatefulWidget {
  const TextDesignEditor({
    super.key,
    required this.onPrint,
    required this.onSaveTemplate,
  });

  final ValueChanged<Uint8List> onPrint;
  final ValueChanged<Uint8List> onSaveTemplate;

  @override
  State<TextDesignEditor> createState() => _TextDesignEditorState();
}

class _TextDesignElement {
  const _TextDesignElement({
    required this.text,
    required this.offset,
    this.size = 24,
    this.bold = false,
    this.alignment = TextAlign.left,
  });

  final String text;
  final Offset offset;
  final double size;
  final bool bold;
  final TextAlign alignment;

  _TextDesignElement copyWith({
    Offset? offset,
    double? size,
    bool? bold,
    TextAlign? alignment,
  }) => _TextDesignElement(
    text: text,
    offset: offset ?? this.offset,
    size: size ?? this.size,
    bold: bold ?? this.bold,
    alignment: alignment ?? this.alignment,
  );
}

class _TextDesignEditorState extends State<TextDesignEditor> {
  static const _canvasWidth = 384.0;
  static const _canvasHeight = 280.0;
  static const _maxElements = 20;
  static const _maxTextLength = 480;

  final _textController = TextEditingController();
  final List<_TextDesignElement> _elements = [];
  int? _selectedIndex;
  bool _rendering = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _addElement(String text) {
    if (text.trim().isEmpty) return;
    if (_elements.length >= _maxElements) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ein Design kann höchstens 20 Elemente enthalten.'),
        ),
      );
      return;
    }
    setState(() {
      _elements.add(
        _TextDesignElement(
          text: text.trim(),
          offset: Offset(14, (18 + _elements.length * 34.0).clamp(18, 236)),
        ),
      );
      _selectedIndex = _elements.length - 1;
    });
  }

  void _selectAt(Offset position, Size size) {
    if (_elements.isEmpty) return;
    final designPoint = Offset(
      position.dx * _canvasWidth / size.width,
      position.dy * _canvasHeight / size.height,
    );
    var nearest = 0;
    var nearestDistance = double.infinity;
    for (var i = 0; i < _elements.length; i++) {
      final distance = (designPoint - _elements[i].offset).distance;
      if (distance < nearestDistance) {
        nearest = i;
        nearestDistance = distance;
      }
    }
    setState(() => _selectedIndex = nearest);
  }

  void _moveSelected(Offset position, Size size) {
    final index = _selectedIndex;
    if (index == null || index >= _elements.length) return;
    final offset = Offset(
      (position.dx * _canvasWidth / size.width).clamp(0, _canvasWidth - 8),
      (position.dy * _canvasHeight / size.height).clamp(0, _canvasHeight - 8),
    );
    setState(() {
      _elements[index] = _elements[index].copyWith(offset: offset);
    });
  }

  Future<void> _exportDesign({required bool saveTemplate}) async {
    if (_elements.isEmpty || _rendering) return;
    setState(() => _rendering = true);
    ui.Picture? picture;
    ui.Image? image;
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      _TextDesignPainter(
        _elements,
      ).paint(canvas, const Size(_canvasWidth, _canvasHeight));
      picture = recorder.endRecording();
      image = await picture.toImage(
        _canvasWidth.toInt(),
        _canvasHeight.toInt(),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data != null && mounted) {
        final bytes = data.buffer.asUint8List();
        if (saveTemplate) {
          widget.onSaveTemplate(bytes);
        } else {
          widget.onPrint(bytes);
        }
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Textdesign konnte nicht erstellt werden.'),
          ),
        );
      }
    } finally {
      image?.dispose();
      picture?.dispose();
      if (mounted) setState(() => _rendering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected =
        _selectedIndex == null || _selectedIndex! >= _elements.length
        ? null
        : _elements[_selectedIndex!];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _textController,
          minLines: 1,
          maxLines: 4,
          maxLength: _maxTextLength,
          decoration: InputDecoration(
            labelText: 'Text hinzufügen',
            suffixIcon: IconButton(
              tooltip: 'Text auf der Druckfläche hinzufügen',
              onPressed: () {
                _addElement(_textController.text);
                _textController.clear();
              },
              icon: const Icon(Icons.add),
            ),
          ),
          onSubmitted: (text) {
            _addElement(text);
            _textController.clear();
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final symbol in const ['★', '✓', '●', '→'])
              Semantics(
                button: true,
                label: 'Symbol $symbol hinzufügen',
                child: OutlinedButton(
                  onPressed: () => _addElement(symbol),
                  child: Text(symbol),
                ),
              ),
            OutlinedButton.icon(
              onPressed: _selectedIndex == null
                  ? null
                  : () => setState(() {
                      _elements.removeAt(_selectedIndex!);
                      _selectedIndex = _elements.isEmpty
                          ? null
                          : _elements.length - 1;
                    }),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Auswahl entfernen'),
            ),
            TextButton(
              onPressed: _elements.isEmpty
                  ? null
                  : () => setState(() {
                      _elements.clear();
                      _selectedIndex = null;
                    }),
              child: const Text('Design zurücksetzen'),
            ),
          ],
        ),
        if (selected != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text('Schriftgröße ${selected.size.round()} px')),
              IconButton(
                tooltip: 'Fett ein- oder ausschalten',
                onPressed: () => setState(() {
                  _elements[_selectedIndex!] = selected.copyWith(
                    bold: !selected.bold,
                  );
                }),
                icon: Icon(
                  Icons.format_bold,
                  color: selected.bold ? scheme.primary : null,
                ),
              ),
              SegmentedButton<TextAlign>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: TextAlign.left,
                    icon: Icon(Icons.format_align_left),
                  ),
                  ButtonSegment(
                    value: TextAlign.center,
                    icon: Icon(Icons.format_align_center),
                  ),
                  ButtonSegment(
                    value: TextAlign.right,
                    icon: Icon(Icons.format_align_right),
                  ),
                ],
                selected: {selected.alignment},
                onSelectionChanged: (values) => setState(() {
                  _elements[_selectedIndex!] = selected.copyWith(
                    alignment: values.first,
                  );
                }),
              ),
            ],
          ),
          Slider(
            value: selected.size,
            min: 12,
            max: 48,
            divisions: 36,
            label: '${selected.size.round()} px',
            semanticFormatterCallback: (value) =>
                'Schriftgröße ${value.round()} Pixel',
            onChanged: (value) => setState(() {
              _elements[_selectedIndex!] = selected.copyWith(size: value);
            }),
          ),
        ],
        const SizedBox(height: 8),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _canvasWidth),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(
                  constraints.maxWidth,
                  constraints.maxWidth * _canvasHeight / _canvasWidth,
                );
                return Semantics(
                  label:
                      'Druckleinwand, 384 Pixel breit, ${_elements.length} Elemente. Elemente lassen sich mit Maus oder Touch verschieben.',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: (details) =>
                        _selectAt(details.localPosition, size),
                    onPanUpdate: (details) =>
                        _moveSelected(details.localPosition, size),
                    child: CustomPaint(
                      size: size,
                      painter: _TextDesignPainter(
                        List.of(_elements),
                        selectedIndex: _selectedIndex,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _elements.isEmpty || _rendering
                    ? null
                    : () => _exportDesign(saveTemplate: false),
                icon: _rendering
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print),
                label: const Text('Design drucken'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _elements.isEmpty || _rendering
                    ? null
                    : () => _exportDesign(saveTemplate: true),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Vorlage speichern'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TextDesignPainter extends CustomPainter {
  const _TextDesignPainter(this.elements, {this.selectedIndex});

  final List<_TextDesignElement> elements;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 384;
    final scaleY = size.height / 280;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    for (var index = 0; index < elements.length; index++) {
      final element = elements[index];
      final painter = TextPainter(
        text: TextSpan(
          text: element.text,
          style: TextStyle(
            color: Colors.black,
            fontSize: element.size * scaleX,
            fontWeight: element.bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        textAlign: element.alignment,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: (384 - element.offset.dx) * scaleX);
      painter.paint(
        canvas,
        Offset(element.offset.dx * scaleX, element.offset.dy * scaleY),
      );
      if (index == selectedIndex) {
        final border = Paint()
          ..color = const Color(0xFF00A9BC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
        canvas.drawRect(
          Rect.fromLTWH(
            element.offset.dx * scaleX - 3,
            element.offset.dy * scaleY - 3,
            painter.width + 6,
            painter.height + 6,
          ),
          border,
        );
      }
      painter.dispose();
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = const Color(0xFFB0BEC5)
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _TextDesignPainter oldDelegate) =>
      !identical(elements, oldDelegate.elements) ||
      selectedIndex != oldDelegate.selectedIndex;
}
