import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/models.dart';
import '../core/utils/image_processor.dart';
import '../services/printer_service.dart';

/// Manages the printer connection lifecycle and exposes printer state to the UI.
class PrinterNotifier extends Notifier<PrinterState> {
  @override
  PrinterState build() {
    final printer = ref.read(printerServiceProvider);
    printer.onUnexpectedDisconnect = _handleUnexpectedDisconnect;
    ref.onDispose(() => printer.onUnexpectedDisconnect = null);
    return const PrinterState();
  }

  PrinterService get _printer => ref.read(printerServiceProvider);

  /// Connects to the given [device] and updates state accordingly.
  Future<void> connect(PrinterDevice device) async {
    state = state.copyWith(
      status: PrinterStatus.connecting,
      connectedDevice: device,
      clearError: true,
    );
    try {
      await _printer.connect(device.deviceId);
      state = state.copyWith(status: PrinterStatus.ready);
    } catch (e) {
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
    final detail = reason?.trim();
    state = state.copyWith(
      status: PrinterStatus.error,
      errorMessage: detail == null || detail.isEmpty
          ? 'Bluetooth-Verbindung zum MXW01 wurde unterbrochen.'
          : 'Bluetooth-Verbindung zum MXW01 wurde unterbrochen: $detail',
      clearProgress: true,
    );
  }

  /// Feeds [lines] blank lines of paper.
  Future<void> feedPaper(int lines) async {
    if (state.status != PrinterStatus.ready) return;
    state = state.copyWith(status: PrinterStatus.feeding);
    try {
      await _printer.feedPaper(
        lines: lines,
        onProgress: (p) =>
            state = state.copyWith(printProgressPercent: p * 100),
      );
      state = state.copyWith(status: PrinterStatus.ready, clearProgress: true);
    } catch (error) {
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
          state = state.copyWith(printProgressPercent: progress * 100);
        },
      );
      state = state.copyWith(status: PrinterStatus.ready, clearProgress: true);
      return true;
    } catch (error) {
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
