import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class PrintHistoryEntry {
  const PrintHistoryEntry({
    required this.id,
    required this.title,
    required this.printedAt,
    required this.success,
    required this.durationMilliseconds,
    required this.imageHeight,
    required this.dataFile,
    required this.settings,
    this.favorite = false,
  });

  final String id;
  final String title;
  final DateTime printedAt;
  final bool success;
  final int durationMilliseconds;
  final int imageHeight;
  final String dataFile;
  final Map<String, Object?> settings;
  final bool favorite;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'printedAt': printedAt.toIso8601String(),
    'success': success,
    'durationMilliseconds': durationMilliseconds,
    'imageHeight': imageHeight,
    'dataFile': dataFile,
    'settings': settings,
    'favorite': favorite,
  };

  factory PrintHistoryEntry.fromJson(Map<String, Object?> json) =>
      PrintHistoryEntry(
        id: json['id']! as String,
        title: json['title']! as String,
        printedAt: DateTime.parse(json['printedAt']! as String),
        success: json['success']! as bool,
        durationMilliseconds: json['durationMilliseconds']! as int,
        imageHeight: json['imageHeight']! as int,
        dataFile: json['dataFile']! as String,
        settings: Map<String, Object?>.from(json['settings']! as Map),
        favorite: json['favorite'] as bool? ?? false,
      );

  PrintHistoryEntry copyWith({bool? favorite, bool? success}) =>
      PrintHistoryEntry(
        id: id,
        title: title,
        printedAt: printedAt,
        success: success ?? this.success,
        durationMilliseconds: durationMilliseconds,
        imageHeight: imageHeight,
        dataFile: dataFile,
        settings: settings,
        favorite: favorite ?? this.favorite,
      );
}

class StudioTemplate {
  const StudioTemplate({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.imageFile,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final String imageFile;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'imageFile': imageFile,
  };

  factory StudioTemplate.fromJson(Map<String, Object?> json) => StudioTemplate(
    id: json['id']! as String,
    title: json['title']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
    imageFile: json['imageFile']! as String,
  );
}

/// Stores only local, already-prepared printer bytes and user-saved PNG designs.
/// The original imported image and its original filename are never copied here.
class LocalStudioStore {
  LocalStudioStore({Directory? rootDirectory}) : _rootDirectory = rootDirectory;

  static const maxHistoryEntries = 50;
  static const maxHistoryBytes = 20 * 1024 * 1024;
  static const maxTemplates = 40;

  final Directory? _rootDirectory;
  int _nextId = 0;

  Future<Directory> _root() async =>
      _rootDirectory ?? await getApplicationSupportDirectory();

  Future<Directory> _collection(String name) async {
    final directory = Directory(
      '${(await _root()).path}${Platform.pathSeparator}$name',
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<List<Map<String, Object?>>> _readIndex(Directory directory) async {
    final file = File('${directory.path}${Platform.pathSeparator}index.json');
    if (!await file.exists()) return [];
    try {
      final decoded = jsonDecode(await file.readAsString()) as List;
      return decoded
          .map((item) => Map<String, Object?>.from(item as Map))
          .toList();
    } on Object {
      return [];
    }
  }

  Future<void> _writeIndex(
    Directory directory,
    List<Map<String, Object?>> rows,
  ) async {
    final file = File('${directory.path}${Platform.pathSeparator}index.json');
    await file.writeAsString(jsonEncode(rows), flush: true);
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}_${_nextId++}';

  Future<List<PrintHistoryEntry>> loadHistory() async {
    final directory = await _collection('history');
    final rows = await _readIndex(directory);
    final entries = <PrintHistoryEntry>[];
    for (final row in rows) {
      try {
        entries.add(PrintHistoryEntry.fromJson(row));
      } on Object {
        // Ignore an incomplete local entry and keep the other records usable.
      }
    }
    entries.sort((left, right) => right.printedAt.compareTo(left.printedAt));
    return entries;
  }

  Future<void> addHistory({
    required String title,
    required Uint8List imageData,
    required int imageHeight,
    required bool success,
    required int durationMilliseconds,
    required Map<String, Object?> settings,
  }) async {
    final directory = await _collection('history');
    final rows = await _readIndex(directory);
    final id = _newId();
    final dataFile = '$id.bin';
    await File(
      '${directory.path}${Platform.pathSeparator}$dataFile',
    ).writeAsBytes(imageData, flush: true);
    rows.add(
      PrintHistoryEntry(
        id: id,
        title: title,
        printedAt: DateTime.now(),
        success: success,
        durationMilliseconds: durationMilliseconds,
        imageHeight: imageHeight,
        dataFile: dataFile,
        settings: settings,
      ).toJson(),
    );
    rows.sort(
      (left, right) =>
          (right['printedAt'] as String).compareTo(left['printedAt'] as String),
    );
    var retainedBytes = 0;
    final retained = <Map<String, Object?>>[];
    for (final row in rows) {
      final filename = row['dataFile'] as String;
      final data = File('${directory.path}${Platform.pathSeparator}$filename');
      final length = await data.exists() ? await data.length() : 0;
      if (retained.length >= maxHistoryEntries ||
          retainedBytes + length > maxHistoryBytes) {
        if (await data.exists()) await data.delete();
        continue;
      }
      retained.add(row);
      retainedBytes += length;
    }
    await _writeIndex(directory, retained);
  }

  Future<Uint8List?> loadPrintData(PrintHistoryEntry entry) async {
    final directory = await _collection('history');
    final file = File(
      '${directory.path}${Platform.pathSeparator}${entry.dataFile}',
    );
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<void> updateHistoryEntry(PrintHistoryEntry updated) async {
    final directory = await _collection('history');
    final rows = await _readIndex(directory);
    final index = rows.indexWhere((row) => row['id'] == updated.id);
    if (index < 0) return;
    rows[index] = updated.toJson();
    await _writeIndex(directory, rows);
  }

  Future<void> removeHistoryEntry(PrintHistoryEntry entry) async {
    final directory = await _collection('history');
    final file = File(
      '${directory.path}${Platform.pathSeparator}${entry.dataFile}',
    );
    if (await file.exists()) await file.delete();
    final rows = await _readIndex(directory)
      ..removeWhere((row) => row['id'] == entry.id);
    await _writeIndex(directory, rows);
  }

  Future<void> clearHistory() async {
    final directory = await _collection('history');
    await directory.delete(recursive: true);
    await directory.create(recursive: true);
  }

  Future<List<StudioTemplate>> loadTemplates() async {
    final directory = await _collection('templates');
    final rows = await _readIndex(directory);
    return rows.map(StudioTemplate.fromJson).toList()
      ..sort((left, right) => right.createdAt.compareTo(left.createdAt));
  }

  Future<void> saveTemplate({
    required String title,
    required Uint8List pngBytes,
  }) async {
    final directory = await _collection('templates');
    final rows = await _readIndex(directory);
    final id = _newId();
    final imageFile = '$id.png';
    await File(
      '${directory.path}${Platform.pathSeparator}$imageFile',
    ).writeAsBytes(pngBytes, flush: true);
    rows.insert(
      0,
      StudioTemplate(
        id: id,
        title: title.trim(),
        createdAt: DateTime.now(),
        imageFile: imageFile,
      ).toJson(),
    );
    for (final row in rows.skip(maxTemplates)) {
      final file = File(
        '${directory.path}${Platform.pathSeparator}${row['imageFile']}',
      );
      if (await file.exists()) await file.delete();
    }
    await _writeIndex(directory, rows.take(maxTemplates).toList());
  }

  Future<Uint8List?> loadTemplateImage(StudioTemplate template) async {
    final directory = await _collection('templates');
    final file = File(
      '${directory.path}${Platform.pathSeparator}${template.imageFile}',
    );
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<void> removeTemplate(StudioTemplate template) async {
    final directory = await _collection('templates');
    final file = File(
      '${directory.path}${Platform.pathSeparator}${template.imageFile}',
    );
    if (await file.exists()) await file.delete();
    final rows = await _readIndex(directory)
      ..removeWhere((row) => row['id'] == template.id);
    await _writeIndex(directory, rows);
  }

  Future<Set<String>> loadGalleryFavorites() async {
    final directory = await _collection('gallery');
    final file = File(
      '${directory.path}${Platform.pathSeparator}favorites.json',
    );
    if (!await file.exists()) return <String>{};
    try {
      final values = jsonDecode(await file.readAsString());
      if (values is! List) return <String>{};
      return values.whereType<String>().toSet();
    } on Object {
      return <String>{};
    }
  }

  Future<void> setGalleryFavorite(String templateId, bool favorite) async {
    final directory = await _collection('gallery');
    final file = File(
      '${directory.path}${Platform.pathSeparator}favorites.json',
    );
    final favorites = await loadGalleryFavorites();
    if (favorite) {
      favorites.add(templateId);
    } else {
      favorites.remove(templateId);
    }
    await file.writeAsString(
      jsonEncode(favorites.toList()..sort()),
      flush: true,
    );
  }
}
