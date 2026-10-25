import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../core/utils/image_processor.dart';

enum TemplateCategory { notes, labels, lists, qrCodes, giftTags }

extension TemplateCategoryLabel on TemplateCategory {
  String get label => switch (this) {
    TemplateCategory.notes => 'Notizen',
    TemplateCategory.labels => 'Etiketten',
    TemplateCategory.lists => 'Listen',
    TemplateCategory.qrCodes => 'QR-Codes',
    TemplateCategory.giftTags => 'Geschenkanhänger',
  };
}

enum TemplateArtwork { note, label, checklist, qrCard, giftTag }

class GalleryTemplate {
  const GalleryTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.artwork,
  });

  final String id;
  final String title;
  final String description;
  final TemplateCategory category;
  final TemplateArtwork artwork;

  static const _allowedJsonKeys = {
    'id',
    'title',
    'description',
    'category',
    'artwork',
  };

  factory GalleryTemplate.fromJson(Map<String, Object?> json) {
    final keys = json.keys.toSet();
    if (keys.length != _allowedJsonKeys.length ||
        !keys.containsAll(_allowedJsonKeys)) {
      throw const FormatException('Unbekannte Vorlagenfelder.');
    }
    final id = _requiredText(json, 'id', maxLength: 64);
    final title = _requiredText(json, 'title', maxLength: 60);
    final description = _requiredText(json, 'description', maxLength: 180);
    if (!RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$').hasMatch(id)) {
      throw const FormatException('Ungültige Vorlagen-ID.');
    }
    if (_containsMarkupOrControl(title) ||
        _containsMarkupOrControl(description)) {
      throw const FormatException('Ungültiger Vorlagentext.');
    }
    final category = TemplateCategory.values.where(
      (value) => value.name == json['category'],
    );
    final artwork = TemplateArtwork.values.where(
      (value) => value.name == json['artwork'],
    );
    if (category.length != 1 || artwork.length != 1) {
      throw const FormatException('Unbekannte Vorlagenkategorie.');
    }
    final item = GalleryTemplate(
      id: id,
      title: title,
      description: description,
      category: category.single,
      artwork: artwork.single,
    );
    if (!_artworkMatchesCategory(item)) {
      throw const FormatException('Vorlage passt nicht zur Kategorie.');
    }
    return item;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'category': category.name,
    'artwork': artwork.name,
  };

  static String _requiredText(
    Map<String, Object?> json,
    String key, {
    required int maxLength,
  }) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty || value.length > maxLength) {
      throw FormatException('Ungültiges Feld: $key.');
    }
    return value.trim();
  }

  static bool _containsMarkupOrControl(String value) =>
      value.contains('<') ||
      value.contains('>') ||
      value.runes.any((rune) => rune < 0x20 && rune != 0x09);

  static bool _artworkMatchesCategory(GalleryTemplate item) =>
      switch (item.artwork) {
        TemplateArtwork.note => item.category == TemplateCategory.notes,
        TemplateArtwork.label => item.category == TemplateCategory.labels,
        TemplateArtwork.checklist => item.category == TemplateCategory.lists,
        TemplateArtwork.qrCard => item.category == TemplateCategory.qrCodes,
        TemplateArtwork.giftTag => item.category == TemplateCategory.giftTags,
      };
}

abstract interface class TemplateCatalogSource {
  Future<List<Map<String, Object?>>> fetchTemplates();
}

class LocalSampleTemplateSource implements TemplateCatalogSource {
  const LocalSampleTemplateSource();

  static const samples = [
    {
      'id': 'sample-notes-lined',
      'title': 'Liniertes Notizblatt',
      'description': 'Kompakter Notizzettel mit Schreibleisten.',
      'category': 'notes',
      'artwork': 'note',
    },
    {
      'id': 'sample-label-simple',
      'title': 'Einfaches Etikett',
      'description': 'Schlichtes Etikett für Namen und Inhalt.',
      'category': 'labels',
      'artwork': 'label',
    },
    {
      'id': 'sample-list-checklist',
      'title': 'Abhakliste',
      'description': 'Liste mit fünf klaren Kontrollfeldern.',
      'category': 'lists',
      'artwork': 'checklist',
    },
    {
      'id': 'sample-qr-card',
      'title': 'QR-Code-Karte',
      'description': 'Erstellt einen QR-Code mit deinem eigenen Inhalt.',
      'category': 'qrCodes',
      'artwork': 'qrCard',
    },
    {
      'id': 'sample-gift-tag',
      'title': 'Geschenkanhänger',
      'description': 'Anhänger mit Feldern für An und Von.',
      'category': 'giftTags',
      'artwork': 'giftTag',
    },
  ];

  @override
  Future<List<Map<String, Object?>>> fetchTemplates() async =>
      samples.map(Map<String, Object?>.of).toList(growable: false);
}

enum TemplateCatalogOrigin { remote, offlineSamples }

class TemplateCatalogResult {
  const TemplateCatalogResult({
    required this.templates,
    required this.origin,
    this.message,
  });

  final List<GalleryTemplate> templates;
  final TemplateCatalogOrigin origin;
  final String? message;
}

/// Validates remote catalog metadata and falls back to bundled samples.
/// A future network adapter can implement [TemplateCatalogSource] without
/// granting templates executable code or arbitrary layout instructions.
class TemplateGalleryRepository {
  const TemplateGalleryRepository({
    this.remoteSource,
    this.offlineSource = const LocalSampleTemplateSource(),
  });

  final TemplateCatalogSource? remoteSource;
  final TemplateCatalogSource offlineSource;

  Future<TemplateCatalogResult> loadCatalog() async {
    if (remoteSource != null) {
      try {
        final remote = _parse(await remoteSource!.fetchTemplates());
        if (remote.isNotEmpty) {
          return TemplateCatalogResult(
            templates: remote,
            origin: TemplateCatalogOrigin.remote,
          );
        }
      } on Object {
        // A failed or invalid remote catalog falls back to bundled samples.
      }
    }
    return TemplateCatalogResult(
      templates: _parse(await offlineSource.fetchTemplates()),
      origin: TemplateCatalogOrigin.offlineSamples,
      message: 'Offline-Katalog mit lokalen Beispielen',
    );
  }

  List<GalleryTemplate> _parse(List<Map<String, Object?>> rows) {
    final ids = <String>{};
    final result = <GalleryTemplate>[];
    for (final row in rows) {
      final item = GalleryTemplate.fromJson(row);
      if (ids.add(item.id)) result.add(item);
    }
    return result;
  }
}

class PreparedTemplateAsset {
  const PreparedTemplateAsset({
    required this.width,
    required this.height,
    required this.printData,
    required this.previewPng,
  });

  final int width;
  final int height;
  final Uint8List printData;
  final Uint8List previewPng;
}

/// Accepts static PNG/JPEG images only, limits their decoded size, and converts
/// them through the same 384-pixel processor used by Studio previews/printing.
class TemplateAssetValidator {
  const TemplateAssetValidator._();

  static const maxEncodedBytes = 5 * 1024 * 1024;
  static const maxPixels = 4096 * 4096;

  static PreparedTemplateAsset prepareRaster(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxEncodedBytes) {
      throw const FormatException('Vorlagenbild ist leer oder zu groß.');
    }
    final img.Image? decoded;
    if (_isPng(bytes)) {
      decoded = img.PngDecoder(maxPixels: maxPixels).decode(bytes, frame: 0);
    } else if (_isJpeg(bytes)) {
      decoded = img.JpegDecoder(maxPixels: maxPixels).decode(bytes, frame: 0);
    } else {
      throw const FormatException(
        'Nur statische PNG- und JPEG-Bilder sind erlaubt.',
      );
    }
    if (decoded == null || decoded.width < 1 || decoded.height < 1) {
      throw const FormatException('Vorlagenbild konnte nicht gelesen werden.');
    }
    final normalizedPng = Uint8List.fromList(img.encodePng(decoded));
    final prepared = ImageProcessor.prepare(normalizedPng);
    if (prepared == null) {
      throw const FormatException(
        'Vorlagenbild konnte nicht vorbereitet werden.',
      );
    }
    return PreparedTemplateAsset(
      width: prepared.width,
      height: prepared.height,
      printData: prepared.data,
      previewPng: prepared.previewPng,
    );
  }

  static bool _isPng(Uint8List bytes) =>
      bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0d &&
      bytes[5] == 0x0a &&
      bytes[6] == 0x1a &&
      bytes[7] == 0x0a;

  static bool _isJpeg(Uint8List bytes) =>
      bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff;
}
