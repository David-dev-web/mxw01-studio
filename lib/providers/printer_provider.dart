import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/models.dart';
import '../core/utils/image_processor.dart';
import '../services/printer_service.dart';
import 'app_preferences_provider.dart';

/// Manages the printer connection lifecycle and exposes printer state to the UI.
class PrinterNotifier extends Notifier<PrinterState> {
  int _operationGeneration = 0;
  Timer? _reconnectTimer;
  @override
  PrinterState build() {
    final printer = ref.read(printerServiceProvider);
    printer.onUnexpectedDisconnect = _handleUnexpectedDisconnect;
    ref.onDispose(() {
      _reconnectTimer?.cancel();
      printer.onUnexpectedDisconnect = null;
    });
    return const PrinterState();
  }

  PrinterService get _printer => ref.read(printerServiceProvider);

  /// Connects to the given [device] and updates state accordingly.
  Future<void> connect(PrinterDevice device) async {
    if (state.status == PrinterStatus.connecting || state.status.isConnected) {
      return;
    }
    final operation = ++_operationGeneration;
    state = state.copyWith(
      status: PrinterStatus.connecting,
      connectedDevice: device,
      clearError: true,
    );
    try {
      await _printer.connect(device.deviceId);
      if (operation != _operationGeneration) return;
      state = state.copyWith(status: PrinterStatus.ready);
      ref
          .read(appPreferencesProvider.notifier)
          .saveLastPrinter(id: device.deviceId, name: device.name);
    } catch (e) {
      if (operation != _operationGeneration) return;
      state = state.copyWith(
        status: PrinterStatus.error,
        errorMessage:
            'Bluetooth-Verbindung fehlgeschlagen: '
            '${e is PrinterException ? e.message : e}',
        clearDevice: true,
      );
    }
  }

  /// Disconnects from the current printer.
  Future<void> disconnect() async {
    _reconnectTimer?.cancel();
    ++_operationGeneration;
    try {
      await _printer.disconnect();
      state = const PrinterState();
    } catch (error) {
      final message = error is PrinterException
          ? error.message
          : error.toString();
      state = state.copyWith(
        status: PrinterStatus.error,
        errorMessage:
            'Bluetooth-Verbindung konnte nicht sauber beendet '
            'werden: $message',
        clearDevice: true,
        clearProgress: true,
      );
    }
  }

  void _handleUnexpectedDisconnect(String? reason) {
    ++_operationGeneration;
    final detail = reason?.trim();
    state = state.copyWith(
      status: PrinterStatus.error,
      errorMessage: detail == null || detail.isEmpty
          ? 'Bluetooth-Verbindung zum MXW01 wurde unterbrochen.'
          : 'Bluetooth-Verbindung zum MXW01 wurde unterbrochen: $detail',
      clearProgress: true,
      clearDevice: true,
    );
    _scheduleReconnect();
  }

  Future<void> reconnectLastPrinter() async {
    final preferences = ref.read(appPreferencesProvider);
    final deviceId = preferences.lastPrinterId;
    if (!preferences.autoReconnect ||
        deviceId == null ||
        deviceId.isEmpty ||
        state.status == PrinterStatus.connecting ||
        state.status.isConnected) {
      return;
    }
    await connect(
      PrinterDevice(
        deviceId: deviceId,
        name: preferences.lastPrinterName ?? 'MXW01',
        rssi: -100,
      ),
    );
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    final preferences = ref.read(appPreferencesProvider);
    if (!preferences.autoReconnect || preferences.lastPrinterId == null) {
      return;
    }
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      unawaited(reconnectLastPrinter());
    });
  }

  /// Feeds [lines] blank lines of paper.
  Future<void> feedPaper(int lines) async {
    if (state.status != PrinterStatus.ready || lines <= 0) return;
    final operation = ++_operationGeneration;
    state = state.copyWith(status: PrinterStatus.feeding);
    try {
      await _printer.feedPaper(
        lines: lines,
        onProgress: (p) {
          if (operation == _operationGeneration) {
            state = state.copyWith(printProgressPercent: p * 100);
          }
        },
      );
      if (operation == _operationGeneration) {
        state = state.copyWith(
          status: PrinterStatus.ready,
          clearProgress: true,
        );
      }
    } catch (error) {
      if (operation != _operationGeneration) return;
      final message = error is PrinterException
          ? error.message
          : error.toString();
      state = state.copyWith(
        status: PrinterStatus.error,
        errorMessage: message,
        clearProgress: true,
      );
    }
  }

  /// Prints a small built-in image to verify the complete image print path.
  Future<bool> printTestPattern() async {
    if (state.status != PrinterStatus.ready) return false;
    try {
      return await printImage(
        imageData: ImageProcessor.createTestPattern(),
        imageHeight: ImageProcessor.testPatternHeight,
        jobName: 'Testdruck',
      );
    } catch (error) {
      state = state.copyWith(
        status: PrinterStatus.error,
        errorMessage: 'Testdruck fehlgeschlagen: $error',
        clearProgress: true,
      );
      return false;
    }
  }

  /// Sends already-converted image bytes through the existing print service.
  /// The ready-state guard serializes jobs across every UI entry point.
  Future<bool> printImage({
    required Uint8List imageData,
    required int imageHeight,
    String jobName = 'Bilddruck',
  }) async {
    if (state.status != PrinterStatus.ready) return false;
    final operation = ++_operationGeneration;
    state = state.copyWith(
      status: PrinterStatus.printing,
      printProgressPercent: 0,
      clearError: true,
    );

    try {
      await _printer.printImage(
        imageData: imageData,
        imageHeight: imageHeight,
        onProgress: (progress) {
          if (operation == _operationGeneration) {
            state = state.copyWith(printProgressPercent: progress * 100);
          }
        },
      );
      if (operation != _operationGeneration) return false;
      state = state.copyWith(status: PrinterStatus.ready, clearProgress: true);
      return true;
    } catch (error) {
      if (operation != _operationGeneration) return false;
      final message = error is PrinterException
          ? error.message
          : error.toString();
      state = state.copyWith(
        status: PrinterStatus.error,
        errorMessage: '$jobName fehlgeschlagen: $message',
        clearProgress: true,
      );
      return false;
    }
  }
}

final printerProvider = NotifierProvider<PrinterNotifier, PrinterState>(
  PrinterNotifier.new,
);
