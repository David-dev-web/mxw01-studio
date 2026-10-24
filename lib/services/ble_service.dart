import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:universal_ble/universal_ble.dart';

import '../core/constants/ble_constants.dart';
import '../core/models/models.dart';

/// Manages BLE device scanning.
///
/// Scanning is handled here; the actual connection and protocol logic lives in
/// [PrinterService]. This separation mirrors the Python source structure where
/// BleakScanner is distinct from BleakClient.
class BleService {
  BleService() {
    // universal_ble v3: set callback-style handler
    UniversalBle.onScanResult = (BleDevice device) {
      // The plugin callback can outlive the provider that created this service.
      // Never publish after disposal or after the scan has been stopped.
      if (_devicesCtrl.isClosed || !_isScanning) return;
      final name = device.name ?? '';
      if (!name.contains(BleConstants.printerNameFragment)) return;
      final pd = PrinterDevice(
        deviceId: device.deviceId,
        name: name,
        rssi: device.rssi ?? -100,
      );
      final idx = _discovered.indexWhere((d) => d.deviceId == pd.deviceId);
      if (idx == -1) {
        _discovered.add(pd);
      } else {
        _discovered[idx] = pd;
      }
      _devicesCtrl.add(List.unmodifiable(_discovered));
    };
  }

  final StreamController<List<PrinterDevice>> _devicesCtrl =
      StreamController.broadcast(sync: false);
  final List<PrinterDevice> _discovered = [];
  bool _isScanning = false;

  Stream<List<PrinterDevice>> get devicesStream => _devicesCtrl.stream;

  /// Starts a BLE scan, emitting discovered devices to [devicesStream].
  /// Only devices whose name contains [BleConstants.printerNameFragment] are
  /// kept.
  Future<void> startScan() async {
    if (_isScanning) return;
    _isScanning = true;
    _discovered.clear();
    _devicesCtrl.add([]);
    try {
      await UniversalBle.startScan(
        scanFilter: ScanFilter(
          withNamePrefix: [BleConstants.printerNameFragment],
        ),
      );
    } catch (_) {
      _isScanning = false;
      rethrow;
    }
  }

  Future<void> stopScan() async {
    if (!_isScanning) return;
    _isScanning = false;
    await UniversalBle.stopScan();
  }

  void dispose() {
    if (_isScanning) {
      _isScanning = false;
      unawaited(UniversalBle.stopScan().catchError((Object _) {}));
    }
    _devicesCtrl.close();
  }
}

// ─── Riverpod Provider ──────────────────────────────────────────────────────

final bleServiceProvider = Provider<BleService>((ref) {
  final service = BleService();
  ref.onDispose(service.dispose);
  return service;
});
