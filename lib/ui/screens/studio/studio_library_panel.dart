import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/utils/image_processor.dart';
import '../../../services/local_studio_store.dart';
import '../../../services/template_gallery_repository.dart';
import 'template_artwork_renderer.dart';

enum StudioLibraryTab { templates, discover, history }

class StudioLibraryPanel extends StatefulWidget {
  const StudioLibraryPanel({
    super.key,
    required this.store,
    required this.repository,
    required this.initialTab,
    required this.onReprint,
    required this.onUseTemplate,
    required this.onOpenTextEditor,
    required this.onOpenQrEditor,
  });

  final LocalStudioStore store;
  final TemplateGalleryRepository repository;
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
  late Future<Set<String>> _favorites;
  late Future<TemplateCatalogResult> _catalog;
  final _searchController = TextEditingController();
  final Map<String, Future<Uint8List?>> _templateImageFutures = {};
  TemplateCategory? _selectedCategory;
  bool _favoritesOnly = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _reload();
    _catalog = widget.repository.loadCatalog();
  }

  void _reload() {
    _templateImageFutures.clear();
    _history = widget.store.loadHistory();
    _templates = widget.store.loadTemplates();
    _favorites = widget.store.loadGalleryFavorites();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refreshCatalog() {
    setState(() {
      _catalog = widget.repository.loadCatalog();
    });
  }

  Future<void> _toggleFavorite(GalleryTemplate template, bool favorite) async {
    await widget.store.setGalleryFavorite(template.id, favorite);
    if (mounted) {
      setState(() {
        _favorites = widget.store.loadGalleryFavorites();
      });
    }
  }

  Future<Uint8List?> _renderArtwork(GalleryTemplate template) =>
      TemplateArtworkRenderer.render(template.artwork);

  Future<void> _useGalleryTemplate(GalleryTemplate template) async {
    if (template.artwork == TemplateArtwork.qrCard) {
      widget.onOpenQrEditor();
      return;
    }
    final bytes = await _renderArtwork(template);
    if (bytes != null && mounted) widget.onUseTemplate(template.title, bytes);
  }

  Future<void> _saveGalleryTemplate(GalleryTemplate template) async {
    final bytes = await _renderArtwork(template);
    if (bytes == null) {
      widget.onOpenQrEditor();
      return;
    }
    await widget.store.saveTemplate(title: template.title, pngBytes: bytes);
    if (mounted) setState(_reload);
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
      case 'Geschenkanhänger':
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
        LayoutBuilder(
          builder: (context, constraints) {
            const tabs = [
              (StudioLibraryTab.templates, 'Meine Vorlagen'),
              (StudioLibraryTab.discover, 'Entdecken'),
              (StudioLibraryTab.history, 'Druckverlauf'),
            ];
            if (constraints.maxWidth < 520) {
              return DropdownButtonFormField<StudioLibraryTab>(
                initialValue: _tab,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Vorlagenbereich',
                  isDense: true,
                ),
                items: [
                  for (final tab in tabs)
                    DropdownMenuItem(value: tab.$1, child: Text(tab.$2)),
                ],
                onChanged: (tab) {
                  if (tab != null) setState(() => _tab = tab);
                },
              );
            }
            return SegmentedButton<StudioLibraryTab>(
              showSelectedIcon: false,
              segments: [
                for (final tab in tabs)
                  ButtonSegment(value: tab.$1, label: Text(tab.$2)),
              ],
              selected: {_tab},
              onSelectionChanged: (tabs) => setState(() => _tab = tabs.first),
            );
          },
        ),
        const SizedBox(height: 12),
        if (_tab == StudioLibraryTab.templates) _buildTemplates(context),
        if (_tab == StudioLibraryTab.discover) _buildDiscover(context),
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
        ('Geschenkanhänger', Icons.card_giftcard_outlined),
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
      Text('Lokal gespeichert', style: Theme.of(context).textTheme.titleSmall),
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
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  leading: SizedBox(
                    width: 88,
                    child: AspectRatio(
                      aspectRatio: 384 / 180,
                      child: FutureBuilder<Uint8List?>(
                        future: _templateImageFutures.putIfAbsent(
                          template.id,
                          () => widget.store.loadTemplateImage(template),
                        ),
                        builder: (context, imageSnapshot) {
                          final bytes = imageSnapshot.data;
                          return bytes == null
                              ? const ColoredBox(
                                  color: Colors.white,
                                  child: Icon(
                                    Icons.image_not_supported_outlined,
                                  ),
                                )
                              : Image.memory(bytes, fit: BoxFit.contain);
                        },
                      ),
                    ),
                  ),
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

  Widget _buildDiscover(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _searchController,
        decoration: const InputDecoration(
          labelText: 'Vorlagen suchen',
          prefixIcon: Icon(Icons.search),
          border: OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          FilterChip(
            label: const Text('Alle'),
            selected: _selectedCategory == null && !_favoritesOnly,
            onSelected: (_) => setState(() {
              _selectedCategory = null;
              _favoritesOnly = false;
            }),
          ),
          for (final category in TemplateCategory.values)
            FilterChip(
              label: Text(category.label),
              selected: _selectedCategory == category,
              onSelected: (selected) => setState(() {
                _selectedCategory = selected ? category : null;
                _favoritesOnly = false;
              }),
            ),
          FilterChip(
            avatar: const Icon(Icons.star_outline, size: 18),
            label: const Text('Favoriten'),
            selected: _favoritesOnly,
            onSelected: (selected) => setState(() {
              _favoritesOnly = selected;
              if (selected) _selectedCategory = null;
            }),
          ),
        ],
      ),
      const SizedBox(height: 8),
      FutureBuilder<TemplateCatalogResult>(
        future: _catalog,
        builder: (context, catalogSnapshot) {
          if (catalogSnapshot.connectionState != ConnectionState.done) {
            return const _GalleryMessage(
              icon: Icons.cloud_download_outlined,
              message: 'Vorlagenkatalog wird geladen …',
              showProgress: true,
            );
          }
          if (catalogSnapshot.hasError || !catalogSnapshot.hasData) {
            return _GalleryMessage(
              icon: Icons.error_outline,
              message: 'Der Vorlagenkatalog konnte nicht geladen werden.',
              actionLabel: 'Erneut versuchen',
              onAction: _refreshCatalog,
            );
          }
          final result = catalogSnapshot.data!;
          return FutureBuilder<Set<String>>(
            future: _favorites,
            builder: (context, favoriteSnapshot) {
              if (favoriteSnapshot.connectionState != ConnectionState.done) {
                return const _GalleryMessage(
                  icon: Icons.star_outline,
                  message: 'Favoriten werden geladen …',
                  showProgress: true,
                );
              }
              final favorites = favoriteSnapshot.data ?? const <String>{};
              final query = _searchController.text.trim().toLowerCase();
              final items = result.templates.where((template) {
                final matchesCategory =
                    _selectedCategory == null ||
                    template.category == _selectedCategory;
                final matchesFavorite =
                    !_favoritesOnly || favorites.contains(template.id);
                final matchesSearch =
                    query.isEmpty ||
                    '${template.title} ${template.description} ${template.category.label}'
                        .toLowerCase()
                        .contains(query);
                return matchesCategory && matchesFavorite && matchesSearch;
              }).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (result.origin == TemplateCatalogOrigin.offlineSamples)
                    _GalleryMessage(
                      icon: Icons.wifi_off_outlined,
                      message:
                          result.message ??
                          'Lokale Beispielvorlagen werden angezeigt.',
                      actionLabel: 'Neu laden',
                      onAction: _refreshCatalog,
                    ),
                  if (items.isEmpty)
                    const _GalleryMessage(
                      icon: Icons.search_off,
                      message: 'Keine passenden Vorlagen gefunden.',
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        const spacing = 10.0;
                        final columns = (constraints.maxWidth / 250)
                            .floor()
                            .clamp(1, 3);
                        final cardWidth =
                            (constraints.maxWidth - spacing * (columns - 1)) /
                            columns;
                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: [
                            for (final template in items)
                              SizedBox(
                                width: cardWidth,
                                child: _GalleryTemplateCard(
                                  template: template,
                                  favorite: favorites.contains(template.id),
                                  onFavoriteChanged: (value) =>
                                      _toggleFavorite(template, value),
                                  onUse: () => _useGalleryTemplate(template),
                                  onSave: () => _saveGalleryTemplate(template),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                ],
              );
            },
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

class _GalleryMessage extends StatelessWidget {
  const _GalleryMessage({
    required this.icon,
    required this.message,
    this.showProgress = false,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final bool showProgress;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          if (showProgress)
            const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(icon, semanticLabel: message),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    ),
  );
}

class _GalleryTemplateCard extends StatelessWidget {
  const _GalleryTemplateCard({
    required this.template,
    required this.favorite,
    required this.onFavoriteChanged,
    required this.onUse,
    required this.onSave,
  });

  final GalleryTemplate template;
  final bool favorite;
  final ValueChanged<bool> onFavoriteChanged;
  final VoidCallback onUse;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final isQrTemplate = template.artwork == TemplateArtwork.qrCard;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            image: true,
            label: 'Vorschau: ${template.title}',
            child: TemplateArtworkPreview(artwork: template.artwork),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        template.title,
                        style: Theme.of(context).textTheme.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        template.category.label,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: favorite
                      ? 'Favorit entfernen'
                      : 'Als Favorit markieren',
                  onPressed: () => onFavoriteChanged(!favorite),
                  icon: Icon(favorite ? Icons.star : Icons.star_border),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              template.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: onUse,
                  icon: Icon(
                    isQrTemplate ? Icons.qr_code_2 : Icons.open_in_new,
                    size: 18,
                  ),
                  label: Text(isQrTemplate ? 'QR erstellen' : 'Öffnen'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                ),
                if (!isQrTemplate)
                  IconButton(
                    tooltip: 'Lokal speichern',
                    onPressed: onSave,
                    icon: const Icon(Icons.download_for_offline_outlined),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
