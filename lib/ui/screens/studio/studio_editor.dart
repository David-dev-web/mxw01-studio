import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/models.dart';
import '../../../core/utils/image_processor.dart';
import '../../../providers/local_studio_provider.dart';
import '../../../providers/app_preferences_provider.dart';
import '../../../providers/print_queue_provider.dart';
import '../../../providers/printer_provider.dart';
import '../../../services/local_studio_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_surface.dart';
import 'qr_design_editor.dart';
import 'print_queue_panel.dart';
import 'studio_library_panel.dart';
import 'text_design_editor.dart';

enum _StudioTool { image, text, qr, templates, history }

class StudioEditor extends ConsumerStatefulWidget {
  const StudioEditor({super.key, this.compactLayout = false});

  final bool compactLayout;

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
  _StudioTool _tool = _StudioTool.image;
  int _brightness = 0;
  int _contrast = 100;
  int _threshold = 128;
  PrintPreset _preset = PrintPreset.standard;
  DitherMode _ditherMode = DitherMode.threshold;
  bool _dither = false;
  bool _invert = false;
  int _quarterTurns = 0;
  double _scale = 1;
  bool _hasAdjustedImage = false;
  int _processingRevision = 0;
  Timer? _processingTimer;
  bool _imageProcessingActive = false;
  Completer<void>? _imageProcessingIdle;
  int? _queuedProcessingRevision;
  bool _printActionActive = false;

  @override
  void initState() {
    super.initState();
    final preferences = ref.read(appPreferencesProvider);
    _contrast = preferences.defaultContrast;
    _threshold = preferences.defaultThreshold;
    _dither = preferences.defaultDither;
    _ditherMode = preferences.defaultDither
        ? DitherMode.floydSteinberg
        : DitherMode.threshold;
    _sourceBytes = ImageProcessor.createTestPatternPreview();
    _prepared = ImageProcessor.prepare(
      _sourceBytes!,
      contrast: _contrast,
      threshold: _threshold,
      dither: _dither,
      ditherMode: _ditherMode,
    );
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
      final fileLength = await file.length();
      if (fileLength > ImageProcessor.maxSourceBytes) {
        throw ArgumentError('Bitte wähle ein Bild mit höchstens 20 MB aus.');
      }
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
    if (_loading || _printActionActive) return;
    _hasAdjustedImage = true;
    setState(() {
      update();
      _processingError = null;
    });
    _scheduleProcessing();
  }

  void _scheduleProcessing() {
    if (_printActionActive) return;
    _processingTimer?.cancel();
    final revision = ++_processingRevision;
    setState(() => _processing = true);
    _processingTimer = Timer(
      const Duration(milliseconds: 140),
      () => _processImage(revision),
    );
  }

  Future<void> _processImage(int revision) async {
    if (revision != _processingRevision) return;
    if (_imageProcessingActive) {
      _queuedProcessingRevision = revision;
      return;
    }
    final source = _sourceBytes;
    if (source == null) {
      if (mounted && revision == _processingRevision) {
        setState(() => _processing = false);
      }
      return;
    }
    final idle = _beginImageProcessing();
    try {
      final prepared = await ImageProcessor.prepareAsync(
        source,
        brightness: _brightness,
        contrast: _contrast,
        threshold: _threshold,
        dither: _dither,
        ditherMode: _ditherMode,
        invert: _invert,
        quarterTurns: _quarterTurns,
        scale: _scale,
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
      if (mounted && revision == _processingRevision) {
        setState(() {
          _prepared = null;
          _processing = false;
          _processingError = 'Bildverarbeitung fehlgeschlagen: $error';
        });
      }
    } finally {
      _finishImageProcessing(idle);
    }
  }

  Completer<void> _beginImageProcessing() {
    final idle = Completer<void>();
    _imageProcessingActive = true;
    _imageProcessingIdle = idle;
    return idle;
  }

  void _finishImageProcessing(Completer<void> idle) {
    _imageProcessingActive = false;
    if (identical(_imageProcessingIdle, idle)) _imageProcessingIdle = null;
    if (!idle.isCompleted) idle.complete();
    final queuedRevision = _queuedProcessingRevision;
    _queuedProcessingRevision = null;
    if (mounted && queuedRevision == _processingRevision) {
      scheduleMicrotask(() => _processImage(queuedRevision!));
    }
  }

  Future<void> _waitForImageProcessing() async {
    while (_imageProcessingActive) {
      final idle = _imageProcessingIdle;
      if (idle == null) return;
      await idle.future;
    }
  }

  Future<void> _print() async {
    if (_printActionActive) return;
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
    setState(() => _printActionActive = true);
    try {
      await _submitPrint(
        prepared,
        jobName: 'Bilddruck',
        settings: _currentSettings,
      );
    } finally {
      if (mounted) setState(() => _printActionActive = false);
    }
  }

  Future<void> _printDesign(Uint8List source) async {
    if (_printActionActive) return;
    final tool = _tool;
    final jobName = switch (tool) {
      _StudioTool.text => 'Textdesign',
      _StudioTool.qr => 'QR-Code',
      _StudioTool.image => 'Bilddruck',
      _StudioTool.templates || _StudioTool.history => 'Bilddruck',
    };
    final printer = ref.read(printerProvider);
    if (!printer.status.isConnected) {
      _showMessage('Verbinde zuerst den MXW01 im Tab â€žGerÃ¤teâ€œ.');
      return;
    }
    if (printer.status != PrinterStatus.ready) {
      _showMessage('Der Drucker verarbeitet bereits einen Auftrag.');
      return;
    }

    _printActionActive = true;
    _processingTimer?.cancel();
    _queuedProcessingRevision = null;
    final revision = ++_processingRevision;
    setState(() {
      _tool = _StudioTool.image;
      _sourceBytes = source;
      _imageName = jobName;
      _prepared = null;
      _processing = true;
      _processingError = null;
    });
    try {
      final isQrCode = jobName == 'QR-Code';
      await _waitForImageProcessing();
      if (!mounted || revision != _processingRevision) return;
      final idle = _beginImageProcessing();
      PreparedPrintImage? prepared;
      try {
        prepared = await ImageProcessor.prepareAsync(
          source,
          brightness: isQrCode ? 0 : _brightness,
          contrast: isQrCode ? 100 : _contrast,
          threshold: isQrCode ? 128 : _threshold,
          dither: isQrCode ? false : _dither,
          ditherMode: isQrCode ? DitherMode.threshold : _ditherMode,
          invert: false,
          quarterTurns: 0,
          scale: 1,
        );
      } finally {
        _finishImageProcessing(idle);
      }
      if (!mounted || revision != _processingRevision) return;
      setState(() {
        _prepared = prepared;
        _processing = false;
        _processingError = prepared == null
            ? 'Das Design konnte nicht verarbeitet werden.'
            : null;
      });
      if (prepared != null) {
        await _submitPrint(
          prepared,
          jobName: jobName,
          settings: isQrCode
              ? const {'method': 'QR threshold', 'threshold': 128}
              : _currentSettings,
        );
      }
    } catch (error) {
      if (mounted && revision == _processingRevision) {
        setState(() {
          _processing = false;
          _processingError = 'Designverarbeitung fehlgeschlagen: $error';
        });
      }
    } finally {
      if (mounted) setState(() => _printActionActive = false);
    }
  }

  Future<void> _submitPrint(
    PreparedPrintImage prepared, {
    required String jobName,
    required Map<String, Object?> settings,
  }) async {
    final currentPrinter = ref.read(printerProvider);
    if (!currentPrinter.status.isConnected) {
      _showMessage('Verbinde zuerst den MXW01 im Tab â€žGerÃ¤teâ€œ.');
      return;
    }
    if (currentPrinter.status != PrinterStatus.ready) {
      _showMessage('Der Drucker verarbeitet bereits einen Auftrag.');
      return;
    }
    final stopwatch = Stopwatch()..start();
    final succeeded = await ref
        .read(printQueueProvider.notifier)
        .enqueue(
          imageData: prepared.data,
          imageHeight: prepared.height,
          title: jobName,
        );
    stopwatch.stop();
    if (!mounted) return;
    final printer = ref.read(printerProvider);
    try {
      await ref
          .read(localStudioStoreProvider)
          .addHistory(
            title: jobName,
            imageData: prepared.data,
            imageHeight: prepared.height,
            success: succeeded,
            durationMilliseconds: stopwatch.elapsedMilliseconds,
            settings: settings,
          );
    } on Object {
      // A local-history issue must never change the print result.
    }
    if (!mounted) return;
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

  Map<String, Object?> get _currentSettings => {
    'brightness': _brightness,
    'contrast': _contrast,
    'threshold': _threshold,
    'dither': _dither,
    'ditherMode': _ditherMode.name,
    'invert': _invert,
    'quarterTurns': _quarterTurns,
    'scale': _scale,
  };

  Future<void> _saveTemplate(Uint8List bytes) async {
    final controller = TextEditingController(
      text: _tool == _StudioTool.qr ? 'QR-Vorlage' : 'Textvorlage',
    );
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Vorlage lokal speichern'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 48,
          decoration: const InputDecoration(labelText: 'Vorlagenname'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(context, value);
            },
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || !mounted) return;
    try {
      await ref
          .read(localStudioStoreProvider)
          .saveTemplate(title: title, pngBytes: bytes);
      if (mounted) _showMessage('Vorlage „$title“ lokal gespeichert.');
    } on Object catch (error) {
      if (mounted) {
        _showMessage('Vorlage konnte nicht gespeichert werden: $error');
      }
    }
  }

  void _useTemplate(String title, Uint8List bytes) {
    setState(() {
      _tool = _StudioTool.image;
      _sourceBytes = bytes;
      _imageName = title;
      _prepared = null;
      _processingError = null;
    });
    _scheduleProcessing();
  }

  Future<void> _reprint(PrintHistoryEntry entry) async {
    if (_printActionActive) return;
    final printer = ref.read(printerProvider);
    if (!printer.status.isConnected) {
      _showMessage('Verbinde zuerst den MXW01 im Tab „Geräte“.');
      return;
    }
    if (printer.status != PrinterStatus.ready) {
      _showMessage('Der Drucker verarbeitet bereits einen Auftrag.');
      return;
    }
    setState(() => _printActionActive = true);
    try {
      final data = await ref
          .read(localStudioStoreProvider)
          .loadPrintData(entry);
      if (data == null) {
        _showMessage('Die gespeicherten Druckdaten wurden nicht gefunden.');
        return;
      }
      final stopwatch = Stopwatch()..start();
      final succeeded = await ref
          .read(printQueueProvider.notifier)
          .enqueue(
            imageData: data,
            imageHeight: entry.imageHeight,
            title: 'Nachdruck: ${entry.title}',
          );
      stopwatch.stop();
      try {
        await ref
            .read(localStudioStoreProvider)
            .addHistory(
              title: entry.title,
              imageData: data,
              imageHeight: entry.imageHeight,
              success: succeeded,
              durationMilliseconds: stopwatch.elapsedMilliseconds,
              settings: entry.settings,
            );
      } on Object {
        // Keep the completed print outcome if local storage is unavailable.
      }
      if (mounted) {
        _showMessage(
          succeeded ? 'Nachdruck abgeschlossen.' : 'Nachdruck fehlgeschlagen.',
        );
      }
    } finally {
      if (mounted) setState(() => _printActionActive = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appPreferencesProvider, (previous, next) {
      if (previous == null ||
          _hasAdjustedImage ||
          (previous.defaultContrast == next.defaultContrast &&
              previous.defaultThreshold == next.defaultThreshold &&
              previous.defaultDither == next.defaultDither)) {
        return;
      }
      setState(() {
        _contrast = next.defaultContrast;
        _threshold = next.defaultThreshold;
        _dither = next.defaultDither;
        _ditherMode = next.defaultDither
            ? DitherMode.floydSteinberg
            : DitherMode.threshold;
      });
      _scheduleProcessing();
    });
    final printer = ref.watch(
      printerProvider.select(
        (state) => (
          status: state.status,
          progress: state.printProgressPercent,
          error: state.errorMessage,
        ),
      ),
    );
    final scheme = Theme.of(context).colorScheme;
    final compact =
        widget.compactLayout || MediaQuery.sizeOf(context).width < 600;
    final ready = printer.status == PrinterStatus.ready && !_printActionActive;
    final printBusy =
        printer.status == PrinterStatus.printing ||
        printer.status == PrinterStatus.feeding ||
        printer.status == PrinterStatus.connecting;
    final prepared = _prepared;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _StudioHeading(),
        const SizedBox(height: 6),
        SegmentedButton<_StudioTool>(
          showSelectedIcon: false,
          emptySelectionAllowed: true,
          segments: const [
            ButtonSegment(value: _StudioTool.image, label: Text('Bild')),
            ButtonSegment(value: _StudioTool.text, label: Text('Text')),
            ButtonSegment(value: _StudioTool.qr, label: Text('QR-Code')),
          ],
          selected:
              _tool == _StudioTool.templates || _tool == _StudioTool.history
              ? const <_StudioTool>{}
              : {_tool},
          onSelectionChanged: (selection) {
            if (selection.isNotEmpty) {
              setState(() => _tool = selection.first);
            }
          },
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _tool = _StudioTool.templates),
              icon: const Icon(Icons.dashboard_customize_outlined),
              label: const Text('Vorlagen'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
            OutlinedButton.icon(
              onPressed: () => setState(() => _tool = _StudioTool.history),
              icon: const Icon(Icons.history),
              label: const Text('Druckverlauf'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ],
        ),
        const PrintQueuePanel(),
        const SizedBox(height: 8),
        SizedBox(height: compact ? 8 : 14),
        if (_tool == _StudioTool.image) ...[
          _StudioGlassCard(
            compact: compact,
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
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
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
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (prepared != null)
                  RepaintBoundary(child: _PreparedImagePreview(image: prepared))
                else
                  const SizedBox(
                    height: 96,
                    child: Center(child: Icon(Icons.image_outlined, size: 40)),
                  ),
                const SizedBox(height: 6),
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
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _loading || _printActionActive
                          ? null
                          : _importImage,
                      icon: _loading
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('Bild importieren'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed:
                          printer.status.isConnected && !_printActionActive
                          ? _print
                          : null,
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
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ],
                ),
                if (printBusy || printer.progress != null) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          semanticsLabel: 'Druckfortschritt',
                          value: printer.progress == null
                              ? null
                              : printer.progress! / 100,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text('${(printer.progress ?? 0).round()}%'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    liveRegion: true,
                    label: 'Druckstatus: ${printer.status.label}',
                    child: Text(printer.status.label),
                  ),
                ] else if (!ready) ...[
                  const SizedBox(height: 12),
                  _ConnectionHint(status: printer.status),
                ],
                if (printer.status == PrinterStatus.error &&
                    printer.error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    printer.error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.error),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: compact ? 8 : 12),
          _StudioGlassCard(
            compact: compact,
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
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Einstellungen zurücksetzen',
                      onPressed: _loading || _printActionActive
                          ? null
                          : _resetAdjustments,
                      icon: const Icon(Icons.restart_alt),
                    ),
                  ],
                ),
                DropdownButtonFormField<PrintPreset>(
                  initialValue: _preset,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Druck-Preset',
                    isDense: true,
                  ),
                  items: [
                    for (final preset in PrintPreset.values)
                      DropdownMenuItem(
                        value: preset,
                        child: Text(preset.label),
                      ),
                  ],
                  onChanged: _loading || _printActionActive
                      ? null
                      : (preset) {
                          if (preset == null) return;
                          _changeProcessing(() {
                            _preset = preset;
                            _brightness = preset.brightness;
                            _contrast = preset.contrast;
                            _threshold = preset.threshold;
                            _ditherMode = preset.ditherMode;
                            _dither = preset.ditherMode != DitherMode.threshold;
                          });
                        },
                ),
                const SizedBox(height: 4),
                _EditorSlider(
                  title: 'Helligkeit',
                  value: _brightness.toDouble(),
                  min: -100,
                  max: 100,
                  divisions: 200,
                  label: '$_brightness',
                  onChanged: _loading || _printActionActive
                      ? null
                      : (value) => _changeProcessing(
                          () => _brightness = value.round(),
                        ),
                ),
                _EditorSlider(
                  title: 'Kontrast',
                  value: _contrast.toDouble(),
                  min: 0,
                  max: 200,
                  divisions: 200,
                  label: '$_contrast %',
                  onChanged: _loading || _printActionActive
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
                  onValuePressed: _loading || _printActionActive
                      ? null
                      : _editThreshold,
                  onChanged: _loading || _printActionActive
                      ? null
                      : (value) =>
                            _changeProcessing(() => _threshold = value.round()),
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  title: const Text('Erweiterte Bildoptionen'),
                  leading: Icon(Icons.tune, color: scheme.secondary),
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _dither,
                      onChanged: _loading || _printActionActive
                          ? null
                          : (value) => _changeProcessing(() => _dither = value),
                      title: const Text('Dithering aktivieren'),
                      secondary: Icon(Icons.grain, color: scheme.secondary),
                    ),
                    DropdownButtonFormField<DitherMode>(
                      initialValue: _ditherMode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Dithering-Verfahren',
                        isDense: true,
                      ),
                      items: [
                        for (final mode in DitherMode.values)
                          DropdownMenuItem(
                            value: mode,
                            child: Text(mode.label),
                          ),
                      ],
                      onChanged: _loading || _printActionActive
                          ? null
                          : (mode) {
                              if (mode == null) return;
                              _changeProcessing(() {
                                _ditherMode = mode;
                                _dither = mode != DitherMode.threshold;
                              });
                            },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _invert,
                      onChanged: _loading || _printActionActive
                          ? null
                          : (value) => _changeProcessing(() => _invert = value),
                      title: const Text('Schwarz und Weiß invertieren'),
                      secondary: Icon(
                        Icons.invert_colors,
                        color: scheme.secondary,
                      ),
                    ),
                    DropdownButtonFormField<int>(
                      initialValue: _quarterTurns,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Drehung',
                        isDense: true,
                      ),
                      items: [
                        for (var turn = 0; turn < 4; turn++)
                          DropdownMenuItem(
                            value: turn,
                            child: Text('${turn * 90}°'),
                          ),
                      ],
                      onChanged: _loading || _printActionActive
                          ? null
                          : (turns) {
                              if (turns != null) {
                                _changeProcessing(() => _quarterTurns = turns);
                              }
                            },
                    ),
                    const SizedBox(height: 8),
                    _EditorSlider(
                      title: 'Skalierung / Zuschnitt',
                      value: _scale,
                      min: 0.5,
                      max: 2,
                      divisions: 15,
                      label: '${_scale.toStringAsFixed(1)}×',
                      onChanged: _loading || _printActionActive
                          ? null
                          : (value) => _changeProcessing(() => _scale = value),
                    ),
                  ],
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
        ] else if (_tool == _StudioTool.text)
          _StudioGlassCard(
            compact: compact,
            child: TextDesignEditor(
              onPrint: _printDesign,
              onSaveTemplate: _saveTemplate,
            ),
          )
        else if (_tool == _StudioTool.qr)
          _StudioGlassCard(
            compact: compact,
            child: QrDesignEditor(
              onPrint: _printDesign,
              onSaveTemplate: _saveTemplate,
            ),
          )
        else
          _StudioGlassCard(
            compact: compact,
            child: StudioLibraryPanel(
              store: ref.read(localStudioStoreProvider),
              repository: ref.read(templateGalleryRepositoryProvider),
              initialTab: _tool == _StudioTool.history
                  ? StudioLibraryTab.history
                  : StudioLibraryTab.templates,
              onReprint: _reprint,
              onUseTemplate: _useTemplate,
              onOpenTextEditor: () => setState(() => _tool = _StudioTool.text),
              onOpenQrEditor: () => setState(() => _tool = _StudioTool.qr),
            ),
          ),
      ],
    );
  }

  void _resetAdjustments() {
    final defaults = ref.read(appPreferencesProvider);
    _changeProcessing(() {
      _brightness = 0;
      _contrast = defaults.defaultContrast;
      _threshold = defaults.defaultThreshold;
      _dither = defaults.defaultDither;
      _ditherMode = defaults.defaultDither
          ? DitherMode.floydSteinberg
          : DitherMode.threshold;
      _preset = PrintPreset.standard;
      _invert = false;
      _quarterTurns = 0;
      _scale = 1;
    });
  }

  Future<void> _editThreshold() async {
    final controller = TextEditingController(text: '$_threshold');
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Schwellwert eingeben'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 3,
          decoration: const InputDecoration(
            helperText: 'Zahl von 0 bis 255',
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text);
              if (parsed == null || parsed < 0 || parsed > 255) return;
              Navigator.pop(context, parsed);
            },
            child: const Text('Übernehmen'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && mounted) {
      _changeProcessing(() => _threshold = value);
    }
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
    this.onValuePressed,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String label;
  final ValueChanged<double>? onChanged;
  final VoidCallback? onValuePressed;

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
            Semantics(
              button: onValuePressed != null,
              label: '$title: $label',
              value: label,
              child: onValuePressed == null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    )
                  : TextButton(
                      onPressed: onValuePressed,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      child: Text(label),
                    ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: label,
          semanticFormatterCallback: (value) => '$title: ${value.round()}',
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
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Druckstudio',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 1),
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
  const _StudioGlassCard({required this.child, this.compact = false});
  final Widget child;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      borderRadius: 20,
      blurSigma: 3,
      padding: EdgeInsets.all(
        compact || MediaQuery.sizeOf(context).width < 600 ? 12 : 16,
      ),
      child: child,
    );
  }
}
