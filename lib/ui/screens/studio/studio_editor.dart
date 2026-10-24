import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/utils/image_processor.dart';
import '../../../providers/printer_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_surface.dart';

class StudioEditor extends ConsumerStatefulWidget {
  const StudioEditor({super.key});

  @override
  ConsumerState<StudioEditor> createState() => _StudioEditorState();
}

class _StudioEditorState extends ConsumerState<StudioEditor> {
  Uint8List? _sourceBytes;
  PreparedPrintImage? _prepared;
  String _imageName = 'MXW01-Testmuster';
  String? _processingError;
  bool _loading = false;
  bool _processing = false;
  int _brightness = 0;
  int _contrast = 100;
  int _threshold = 128;
  bool _dither = false;
  int _processingRevision = 0;
  Timer? _processingTimer;

  @override
  void initState() {
    super.initState();
    _sourceBytes = ImageProcessor.createTestPatternPreview();
    _prepared = ImageProcessor.prepare(_sourceBytes!);
  }

  @override
  void dispose() {
    _processingTimer?.cancel();
    _processingRevision++;
    super.dispose();
  }

  Future<void> _importImage() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Bilder',
            extensions: ['png', 'jpg', 'jpeg', 'bmp', 'gif'],
          ),
        ],
      );
      if (file == null || !mounted) return;
      setState(() {
        _loading = true;
        _processingError = null;
      });
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _sourceBytes = bytes;
        _imageName = file.name;
        _prepared = null;
      });
      _scheduleProcessing();
    } catch (error) {
      if (mounted) {
        setState(() {
          _processingError = 'Bild konnte nicht geöffnet werden: $error';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changeProcessing(void Function() update) {
    if (_loading) return;
    setState(() {
      update();
      _processingError = null;
    });
    _scheduleProcessing();
  }

  void _scheduleProcessing() {
    _processingTimer?.cancel();
    final revision = ++_processingRevision;
    setState(() => _processing = true);
    _processingTimer = Timer(
      const Duration(milliseconds: 140),
      () => _processImage(revision),
    );
  }

  Future<void> _processImage(int revision) async {
    final source = _sourceBytes;
    if (source == null) return;
    try {
      final prepared = await ImageProcessor.prepareAsync(
        source,
        brightness: _brightness,
        contrast: _contrast,
        threshold: _threshold,
        dither: _dither,
      );
      if (!mounted || revision != _processingRevision) return;
      setState(() {
        _prepared = prepared;
        _processing = false;
        _processingError = prepared == null
            ? 'Dieses Bildformat kann nicht verarbeitet werden.'
            : null;
      });
    } catch (error) {
      if (!mounted || revision != _processingRevision) return;
      setState(() {
        _prepared = null;
        _processing = false;
        _processingError = 'Bildverarbeitung fehlgeschlagen: $error';
      });
    }
  }

  Future<void> _print() async {
    final currentPrinter = ref.read(printerProvider);
    if (!currentPrinter.status.isConnected) {
      _showMessage('Verbinde zuerst den MXW01 im Tab „Geräte“.');
      return;
    }
    if (currentPrinter.status != PrinterStatus.ready) {
      _showMessage('Der Drucker verarbeitet bereits einen Auftrag.');
      return;
    }
    if (_loading) {
      _showMessage('Das Bild wird noch geladen.');
      return;
    }
    final prepared = _prepared;
    if (_processing || prepared == null) {
      _showMessage('Das Bild wird noch vorbereitet.');
      return;
    }
    final succeeded = await ref
        .read(printerProvider.notifier)
        .printImage(
          imageData: prepared.data,
          imageHeight: prepared.height,
          jobName: 'Bilddruck',
        );
    if (!mounted) return;
    final printer = ref.read(printerProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          succeeded
              ? 'Bild erfolgreich gedruckt.'
              : printer.errorMessage ??
                    'Druckauftrag konnte nicht gestartet werden.',
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final printer = ref.watch(printerProvider);
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final ready = printer.status == PrinterStatus.ready;
    final printBusy =
        printer.status == PrinterStatus.printing ||
        printer.status == PrinterStatus.feeding ||
        printer.status == PrinterStatus.connecting;
    final prepared = _prepared;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _StudioHeading(),
        SizedBox(height: compact ? 14 : 20),
        _StudioGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.receipt_long_outlined, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Druckvorschau',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_processing)
                    const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (prepared != null)
                    Text(
                      '${prepared.width} × ${prepared.height}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (prepared != null)
                _PreparedImagePreview(image: prepared)
              else
                const SizedBox(
                  height: 150,
                  child: Center(child: Icon(Icons.image_outlined, size: 40)),
                ),
              const SizedBox(height: 10),
              Text(
                _imageName,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              if (prepared != null)
                Text(
                  '${prepared.data.length} Byte · Schwarzweiß-Druckdaten',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (_processingError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _processingError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.error),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _importImage,
                    icon: _loading
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('Bild importieren'),
                  ),
                  FilledButton.icon(
                    onPressed: printer.status.isConnected ? _print : null,
                    icon: _processing
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.print_rounded),
                    label: Text(
                      !printer.status.isConnected
                          ? 'Drucker verbinden'
                          : printBusy
                          ? 'Drucker beschäftigt'
                          : _processing
                          ? 'Bild wird vorbereitet'
                          : 'Jetzt drucken',
                    ),
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 22 : 28,
                        vertical: 16,
                      ),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],
              ),
              if (printBusy || printer.printProgressPercent != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: printer.printProgressPercent == null
                            ? null
                            : printer.printProgressPercent! / 100,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('${(printer.printProgressPercent ?? 0).round()}%'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(printer.status.label),
              ] else if (!ready) ...[
                const SizedBox(height: 12),
                _ConnectionHint(status: printer.status),
              ],
              if (printer.status == PrinterStatus.error &&
                  printer.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  printer.errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.error),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: compact ? 12 : 16),
        _StudioGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.tune_rounded, color: scheme.tertiary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Bildanpassung',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _loading ? null : _resetAdjustments,
                    child: const Text('Zurücksetzen'),
                  ),
                ],
              ),
              _EditorSlider(
                title: 'Helligkeit',
                value: _brightness.toDouble(),
                min: -100,
                max: 100,
                divisions: 200,
                label: '$_brightness',
                onChanged: _loading
                    ? null
                    : (value) =>
                          _changeProcessing(() => _brightness = value.round()),
              ),
              _EditorSlider(
                title: 'Kontrast',
                value: _contrast.toDouble(),
                min: 0,
                max: 200,
                divisions: 200,
                label: '$_contrast %',
                onChanged: _loading
                    ? null
                    : (value) =>
                          _changeProcessing(() => _contrast = value.round()),
              ),
              _EditorSlider(
                title: 'Schwellwert',
                value: _threshold.toDouble(),
                min: 0,
                max: 255,
                divisions: 255,
                label: '$_threshold',
                onChanged: _loading
                    ? null
                    : (value) =>
                          _changeProcessing(() => _threshold = value.round()),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _dither,
                onChanged: _loading
                    ? null
                    : (value) => _changeProcessing(() => _dither = value),
                title: const Text('Floyd–Steinberg-Dithering'),
                subtitle: const Text(
                  'Erhält in Fotos feinere Helligkeitsabstufungen.',
                ),
                secondary: Icon(Icons.grain, color: scheme.secondary),
              ),
              if (_processing) ...[
                const SizedBox(height: 4),
                const LinearProgressIndicator(),
                const SizedBox(height: 4),
                Text(
                  'Vorschau wird aktualisiert …',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _resetAdjustments() {
    _changeProcessing(() {
      _brightness = 0;
      _contrast = 100;
      _threshold = 128;
      _dither = false;
    });
  }
}

class _PreparedImagePreview extends StatelessWidget {
  const _PreparedImagePreview({required this.image});
  final PreparedPrintImage image;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final imageWidth = constraints.maxWidth;
            final imageHeight = imageWidth * image.height / image.width;
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: SingleChildScrollView(
                child: Container(
                  width: imageWidth,
                  height: imageHeight,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.20),
                        blurRadius: 16,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Image.memory(
                    image.previewPng,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.none,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EditorSlider extends StatelessWidget {
  const _EditorSlider({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.label,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String label;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: label,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ConnectionHint extends StatelessWidget {
  const _ConnectionHint({required this.status});
  final PrinterStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isError = status == PrinterStatus.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: (isError ? scheme.errorContainer : scheme.secondaryContainer)
            .withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (isError ? scheme.error : scheme.outline).withValues(
            alpha: 0.24,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.bluetooth_disabled : Icons.bluetooth_searching,
            color: isError
                ? scheme.onErrorContainer
                : scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isError
                  ? 'Druckerverbindung prüfen und erneut verbinden.'
                  : 'Zum Drucken den MXW01 im Tab „Geräte“ verbinden.',
              style: TextStyle(
                color: isError
                    ? scheme.onErrorContainer
                    : scheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudioHeading extends StatelessWidget {
  const _StudioHeading();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: AppTheme.headerGradient(scheme),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Druckstudio',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Bild importieren, optimieren und auf 384 Pixel Druckbreite vorbereiten.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _StudioGlassCard extends StatelessWidget {
  const _StudioGlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      borderRadius: 24,
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 14 : 20),
      child: child,
    );
  }
}
