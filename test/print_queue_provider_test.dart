import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mxw01_studio/core/models/models.dart';
import 'package:mxw01_studio/providers/print_queue_provider.dart';
import 'package:mxw01_studio/providers/printer_provider.dart';
import 'package:mxw01_studio/services/printer_service.dart';

class _QueuedPrinterService extends PrinterService {
  final calls = <Completer<void>>[];

  @override
  Future<void> connect(String deviceId) async {}

  @override
  Future<void> printImage({
    required Uint8List imageData,
    required int imageHeight,
    void Function(double)? onProgress,
  }) async {
    onProgress?.call(1);
    final completion = Completer<void>();
    calls.add(completion);
    await completion.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('runs queued print jobs one at a time', () async {
    final service = _QueuedPrinterService();
    final container = ProviderContainer(
      overrides: [printerServiceProvider.overrideWithValue(service)],
    );
    addTearDown(container.dispose);
    await container
        .read(printerProvider.notifier)
        .connect(
          const PrinterDevice(deviceId: 'queue', name: 'MXW', rssi: -50),
        );

    final queue = container.read(printQueueProvider.notifier);
    final first = queue.enqueue(
      imageData: Uint8List(48),
      imageHeight: 1,
      title: 'Erster Auftrag',
    );
    final second = queue.enqueue(
      imageData: Uint8List(48),
      imageHeight: 1,
      title: 'Zweiter Auftrag',
    );

    await Future<void>.delayed(Duration.zero);
    expect(service.calls, hasLength(1));
    expect(
      container.read(printQueueProvider).map((item) => item.status),
      containsAll([PrintQueueStatus.processing, PrintQueueStatus.pending]),
    );

    service.calls.first.complete();
    expect(await first, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(service.calls, hasLength(2));
    service.calls.last.complete();
    expect(await second, isTrue);

    expect(
      container.read(printQueueProvider).map((item) => item.status),
      everyElement(PrintQueueStatus.completed),
    );
  });
}
