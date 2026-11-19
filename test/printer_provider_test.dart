import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mxw01_studio/core/models/models.dart';
import 'package:mxw01_studio/providers/printer_provider.dart';
import 'package:mxw01_studio/services/printer_service.dart';

class _ControlledPrinterService extends PrinterService {
  int printCalls = 0;
  final Completer<void> printCompleter = Completer<void>();

  @override
  Future<void> connect(String deviceId) async {}

  @override
  Future<void> printImage({
    required Uint8List imageData,
    required int imageHeight,
    void Function(double)? onProgress,
  }) async {
    printCalls++;
    onProgress?.call(0.5);
    await printCompleter.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'serializes rapid print requests and resets state after a failure',
    () async {
      final service = _ControlledPrinterService();
      final container = ProviderContainer(
        overrides: [printerServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(printerProvider.notifier);
      await notifier.connect(
        const PrinterDevice(deviceId: 'test', name: 'MXW', rssi: -40),
      );
      expect(container.read(printerProvider).status, PrinterStatus.ready);

      final first = notifier.printImage(
        imageData: Uint8List(48),
        imageHeight: 1,
      );
      final second = notifier.printImage(
        imageData: Uint8List(48),
        imageHeight: 1,
      );

      expect(await second, isFalse);
      expect(service.printCalls, 1);
      service.printCompleter.completeError(
        const PrinterException('Link verloren'),
      );
      expect(await first, isFalse);

      final state = container.read(printerProvider);
      expect(state.status, PrinterStatus.error);
      expect(state.printProgressPercent, isNull);
      expect(state.errorMessage, contains('Bilddruck fehlgeschlagen'));
    },
  );
}
