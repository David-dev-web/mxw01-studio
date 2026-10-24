import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/ble_constants.dart';
import '../core/models/models.dart';
import '../services/ble_service.dart';

/// Drives BLE scanning and exposes the list of discovered printers.
class BleNotifier extends Notifier<BleState> {
  Timer? _scanTimer;
  int _scanGeneration = 0;
  bool _isDisposed = false;

  @override
  BleState build() {
    final subscription = _ble.devicesStream.listen(
      (devices) {
        // StreamController.broadcast dispatches asynchronously. This single
        // subscription keeps plugin callbacks out of widget builds and avoids
        // accumulating listeners across scan attempts.
        if (!_isDisposed && state.isScanning) {
          state = state.copyWith(discoveredDevices: devices);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (_isDisposed) return;
        state = state.copyWith(
          isScanning: false,
          errorMessage: 'Bluetooth-Suche fehlgeschlagen: $error',
        );
      },
    );
    ref.onDispose(() {
      _isDisposed = true;
      _scanGeneration++;
      _scanTimer?.cancel();
      unawaited(subscription.cancel());
    });
    return const BleState();
  }

  BleService get _ble => ref.read(bleServiceProvider);

  Future<void> startScan() async {
    if (state.isScanning) return;
    final generation = ++_scanGeneration;
    _scanTimer?.cancel();
    state = state.copyWith(isScanning: true, clearError: true);
    try {
      state = state.copyWith(discoveredDevices: []);
      await _ble.startScan();
      if (generation != _scanGeneration) return;
      _scanTimer = Timer(BleConstants.scanDuration, () {
        unawaited(stopScan());
      });
    } catch (e) {
      if (generation == _scanGeneration) {
        state = state.copyWith(
          isScanning: false,
          errorMessage: 'Bluetooth-Suche fehlgeschlagen: $e',
        );
      }
    }
  }

  Future<void> stopScan() async {
    if (!state.isScanning) return;
    ++_scanGeneration;
    _scanTimer?.cancel();
    try {
      await _ble.stopScan();
      state = state.copyWith(isScanning: false);
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        errorMessage: 'Bluetooth-Suche konnte nicht beendet werden: $e',
      );
    }
  }
}

final bleProvider = NotifierProvider<BleNotifier, BleState>(BleNotifier.new);
