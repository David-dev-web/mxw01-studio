import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'printer_provider.dart';

enum PrintQueueStatus { pending, processing, completed, failed }

class PrintQueueItem {
  const PrintQueueItem({
    required this.id,
    required this.title,
    required this.imageData,
    required this.imageHeight,
    required this.status,
  });

  final String id;
  final String title;
  final Uint8List imageData;
  final int imageHeight;
  final PrintQueueStatus status;

  PrintQueueItem copyWith({PrintQueueStatus? status}) => PrintQueueItem(
    id: id,
    title: title,
    imageData: imageData,
    imageHeight: imageHeight,
    status: status ?? this.status,
  );
}

/// Serializes prepared print jobs from every UI entry point.
///
/// A small in-memory cap keeps queued designs bounded on older devices.
class PrintQueueNotifier extends Notifier<List<PrintQueueItem>> {
  static const maxActiveJobs = 3;
  final Map<String, Completer<bool>> _completers = {};
  var _nextId = 0;
  var _draining = false;

  @override
  List<PrintQueueItem> build() {
    ref.onDispose(() {
      for (final completer in _completers.values) {
        if (!completer.isCompleted) completer.complete(false);
      }
      _completers.clear();
    });
    return const [];
  }

  Future<bool> enqueue({
    required Uint8List imageData,
    required int imageHeight,
    required String title,
  }) {
    final activeCount = state
        .where(
          (item) =>
              item.status == PrintQueueStatus.pending ||
              item.status == PrintQueueStatus.processing,
        )
        .length;
    if (activeCount >= maxActiveJobs) return Future.value(false);

    final id = '${DateTime.now().microsecondsSinceEpoch}_${_nextId++}';
    final completer = Completer<bool>();
    _completers[id] = completer;
    state = [
      ...state,
      PrintQueueItem(
        id: id,
        title: title,
        imageData: Uint8List.fromList(imageData),
        imageHeight: imageHeight,
        status: PrintQueueStatus.pending,
      ),
    ];
    unawaited(_drain());
    return completer.future;
  }

  void clearFinished() {
    state = state
        .where(
          (item) =>
              item.status == PrintQueueStatus.pending ||
              item.status == PrintQueueStatus.processing,
        )
        .toList(growable: false);
  }

  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;
    try {
      while (ref.mounted) {
        final next = state.where(
          (item) => item.status == PrintQueueStatus.pending,
        );
        if (next.isEmpty) return;
        final item = next.first;
        _replace(item.copyWith(status: PrintQueueStatus.processing));
        final success = await ref
            .read(printerProvider.notifier)
            .printImage(
              imageData: item.imageData,
              imageHeight: item.imageHeight,
              jobName: item.title,
            );
        if (!ref.mounted) return;
        _replace(
          item.copyWith(
            status: success
                ? PrintQueueStatus.completed
                : PrintQueueStatus.failed,
          ),
        );
        _completers.remove(item.id)?.complete(success);
      }
    } finally {
      _draining = false;
      if (ref.mounted &&
          state.any((item) => item.status == PrintQueueStatus.pending)) {
        unawaited(_drain());
      }
    }
  }

  void _replace(PrintQueueItem replacement) {
    state = [
      for (final item in state) item.id == replacement.id ? replacement : item,
    ];
  }
}

final printQueueProvider =
    NotifierProvider<PrintQueueNotifier, List<PrintQueueItem>>(
      PrintQueueNotifier.new,
    );
