import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/utils/image_processor.dart';
import '../../../services/local_studio_store.dart';

enum StudioLibraryTab { templates, history }

class StudioLibraryPanel extends StatefulWidget {
  const StudioLibraryPanel({
    super.key,
    required this.store,
    required this.initialTab,
    required this.onReprint,
    required this.onUseTemplate,
    required this.onOpenTextEditor,
    required this.onOpenQrEditor,
  });

  final LocalStudioStore store;
  final StudioLibraryTab initialTab;
  final ValueChanged<PrintHistoryEntry> onReprint;
  final void Function(String title, Uint8List imageBytes) onUseTemplate;
  final VoidCallback onOpenTextEditor;
  final VoidCallback onOpenQrEditor;

  @override
  State<StudioLibraryPanel> createState() => _StudioLibraryPanelState();
}

class _StudioLibraryPanelState extends State<StudioLibraryPanel> {
  late StudioLibraryTab _tab;
  late Future<List<PrintHistoryEntry>> _history;
  late Future<List<StudioTemplate>> _templates;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _reload();
  }

  void _reload() {
    _history = widget.store.loadHistory();
    _templates = widget.store.loadTemplates();
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Druckverlauf löschen?'),
        content: const Text(
          'Alle lokal gespeicherten Druckdaten werden entfernt.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verlauf löschen'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.store.clearHistory();
    if (mounted) setState(_reload);
  }

  Future<void> _renderBuiltIn(String title) async {
    if (title == 'QR-Code-Karte') {
      widget.onOpenQrEditor();
      return;
    }
    if (title == 'Freies Design') {
      widget.onOpenTextEditor();
      return;
    }
    if (title == 'Testseite') {
      widget.onUseTemplate(title, ImageProcessor.createTestPatternPreview());
      return;
    }
    const width = 384.0;
    const height = 280.0;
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
      double size = 26,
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
      )..layout(maxWidth: width - offset.dx - 16);
      painter.paint(canvas, offset);
      painter.dispose();
    }

    switch (title) {
      case 'Notizzettel':
        drawText('Notiz', const Offset(18, 16), size: 32, bold: true);
        for (var y = 80.0; y < height - 20; y += 36) {
          canvas.drawLine(
            Offset(18, y),
            Offset(width - 18, y),
            Paint()
              ..color = const Color(0xFFB0BEC5)
              ..strokeWidth = 1.5,
          );
        }
      case 'To-do-Liste':
        drawText('To-do', const Offset(18, 16), size: 32, bold: true);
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
      case 'Einfaches Etikett':
        drawText('ETIKETT', const Offset(22, 24), size: 24, bold: true);
        canvas.drawLine(
          const Offset(20, 68),
          const Offset(width - 20, 68),
          border,
        );
        drawText('Name', const Offset(20, 94), size: 18);
        drawText('Inhalt', const Offset(20, 146), size: 18);
        drawText('Datum', const Offset(20, 198), size: 18);
      default:
        return;
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data != null && mounted) {
      widget.onUseTemplate(title, data.buffer.asUint8List());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<StudioLibraryTab>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: StudioLibraryTab.templates,
              label: Text('Vorlagen'),
            ),
            ButtonSegment(
              value: StudioLibraryTab.history,
              label: Text('Druckverlauf'),
            ),
          ],
          selected: {_tab},
          onSelectionChanged: (tabs) => setState(() => _tab = tabs.first),
        ),
        const SizedBox(height: 12),
        if (_tab == StudioLibraryTab.templates) _buildTemplates(context),
        if (_tab == StudioLibraryTab.history) _buildHistory(context),
      ],
    );
  }

  Widget _buildTemplates(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final template in const [
        ('Notizzettel', Icons.notes_outlined),
        ('To-do-Liste', Icons.checklist),
        ('Einfaches Etikett', Icons.sell_outlined),
        ('QR-Code-Karte', Icons.qr_code_2),
        ('Testseite', Icons.receipt_long_outlined),
        ('Freies Design', Icons.draw_outlined),
      ])
        ListTile(
          leading: Icon(template.$2),
          title: Text(template.$1),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _renderBuiltIn(template.$1),
        ),
      const Divider(),
      Text('Eigene Vorlagen', style: Theme.of(context).textTheme.titleSmall),
      FutureBuilder<List<StudioTemplate>>(
        future: _templates,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final templates = snapshot.data ?? const <StudioTemplate>[];
          if (templates.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Noch keine eigenen Vorlagen gespeichert.'),
            );
          }
          return Column(
            children: [
              for (final template in templates)
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(template.title),
                  trailing: IconButton(
                    tooltip: 'Vorlage löschen',
                    onPressed: () async {
                      await widget.store.removeTemplate(template);
                      if (mounted) setState(_reload);
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                  onTap: () async {
                    final bytes = await widget.store.loadTemplateImage(
                      template,
                    );
                    if (bytes != null && mounted) {
                      widget.onUseTemplate(template.title, bytes);
                    }
                  },
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget _buildHistory(
    BuildContext context,
  ) => FutureBuilder<List<PrintHistoryEntry>>(
    future: _history,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      final entries = snapshot.data ?? const <PrintHistoryEntry>[];
      if (entries.isEmpty) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Text('Gedruckte Aufträge erscheinen hier lokal.'),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: _clearHistory,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Verlauf löschen'),
            ),
          ),
          for (final entry in entries)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    Icon(
                      entry.success
                          ? Icons.check_circle_outline
                          : Icons.error_outline,
                      color: entry.success
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.title,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${entry.success ? 'Abgeschlossen' : 'Fehlgeschlagen'} · ${entry.printedAt.toLocal().toString().substring(0, 16)} · ${entry.durationMilliseconds} ms',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            'Druckdaten: ${entry.imageHeight} Zeilen',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (entry.settings.isNotEmpty)
                            Text(
                              entry.settings.entries
                                  .map(
                                    (setting) =>
                                        '${setting.key}: ${setting.value}',
                                  )
                                  .join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: entry.favorite
                          ? 'Favorit entfernen'
                          : 'Als Favorit markieren',
                      onPressed: () async {
                        await widget.store.updateHistoryEntry(
                          entry.copyWith(favorite: !entry.favorite),
                        );
                        if (mounted) setState(_reload);
                      },
                      icon: Icon(
                        entry.favorite ? Icons.star : Icons.star_border,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Erneut drucken',
                      onPressed: () => widget.onReprint(entry),
                      icon: const Icon(Icons.print_outlined),
                    ),
                    IconButton(
                      tooltip: 'Eintrag entfernen',
                      onPressed: () async {
                        await widget.store.removeHistoryEntry(entry);
                        if (mounted) setState(_reload);
                      },
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Es werden nur die bereits erzeugten Druckdaten gespeichert, nicht die importierte Originaldatei.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
    },
  );
}
