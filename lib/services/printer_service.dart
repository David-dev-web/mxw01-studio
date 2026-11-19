import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:universal_ble/universal_ble.dart';

import '../core/constants/ble_constants.dart';
import '../core/utils/command_builder.dart';

/// Implements the full MXW01 printer protocol over BLE.
///
/// Mirrors the Python functions [run_print_job] and [run_feed_paper].
/// Separation of concerns: this class knows nothing about the UI; it only
/// speaks BLE bytes.
class PrinterService {
  PrinterService() {
    // universal_ble v3: callback-style notification handler
    UniversalBle.onValueChange = (BleCharacteristicValue update) {
      final deviceId = update.deviceId;
      final characteristicId = update.characteristicId;
      final value = update.value;
      if (deviceId != _connectedDeviceId) return;
      if (characteristicId.toLowerCase() !=
          BleConstants.notifyUuid.toLowerCase()) {
        return;
      }

      final (:commandId, :payload) = ResponseParser.parse(value);
      if (commandId != null) {
        _responses[commandId] = payload;
        _notifyCtrl.add((commandId, payload));
      }
    };
    UniversalBle.onConnectionChange = (change) {
      if (change.deviceId != _connectedDeviceId || change.isConnected) return;

      _clearConnectionState();
      if (!_isDisconnecting) onUnexpectedDisconnect?.call(change.error);
    };
  }

  /// Receives unexpected link-loss details for the connected printer.
  void Function(String? error)? onUnexpectedDisconnect;

  // Pending notification responses keyed by command ID.
  final Map<int, Uint8List?> _responses = {};
  final _notifyCtrl = StreamController<(int, Uint8List?)>.broadcast();
  final Map<String, String> _serviceByCharacteristic = {};
  final Map<String, Set<CharacteristicProperty>> _propertiesByCharacteristic =
      {};

  String? _connectedDeviceId;
  bool _isDisconnecting = false;
  Completer<void> _connectionLost = Completer<void>();
  bool get isConnected => _connectedDeviceId != null;

  // ─── Connection ──────────────────────────────────────────────────────────

  /// Connects to the printer at [deviceId] and enables notifications.
  Future<void> connect(String deviceId) async {
    try {
      await UniversalBle.connect(
        deviceId,
      ).timeout(BleConstants.connectionTimeout);
    } catch (error) {
      throw PrinterException(
        'Geräteverbindung fehlgeschlagen: ${_describeBleError(error)}',
      );
    }
    _connectedDeviceId = deviceId;
    _connectionLost = Completer<void>();

    try {
      final services = await UniversalBle.discoverServices(
        deviceId,
      ).timeout(BleConstants.gattSetupTimeout);
      _serviceByCharacteristic.clear();
      _propertiesByCharacteristic.clear();
      _serviceByCharacteristic.addAll(_findCharacteristicServices(services));

      await UniversalBle.subscribeNotifications(
        deviceId,
        _serviceFor(BleConstants.notifyUuid),
        BleConstants.notifyUuid,
      ).timeout(BleConstants.gattSetupTimeout);
    } catch (error) {
      _connectedDeviceId = null;
      _serviceByCharacteristic.clear();
      _propertiesByCharacteristic.clear();
      try {
        await UniversalBle.disconnect(deviceId);
      } catch (_) {
        // Preserve the GATT discovery/subscription error for the UI.
      }
      if (error is PrinterException) rethrow;
      throw PrinterException(
        'GATT-Initialisierung fehlgeschlagen: '
        '${_describeBleError(error)}',
      );
    }
  }

  Map<String, String> _findCharacteristicServices(List<BleService> services) {
    final requiredCharacteristics = {
      BleConstants.controlWriteUuid.toLowerCase(),
      BleConstants.notifyUuid.toLowerCase(),
      BleConstants.dataWriteUuid.toLowerCase(),
    };
    final serviceByCharacteristic = <String, String>{};

    for (final service in services) {
      for (final characteristic in service.characteristics) {
        final characteristicUuid = characteristic.uuid.toLowerCase();
        if (!requiredCharacteristics.contains(characteristicUuid)) continue;

        final previousService = serviceByCharacteristic[characteristicUuid];
        if (previousService != null &&
            previousService.toLowerCase() != service.uuid.toLowerCase()) {
          throw PrinterException(
            'Characteristic $characteristicUuid wurde in mehreren '
            'GATT-Services gefunden.',
          );
        }
        serviceByCharacteristic[characteristicUuid] = service.uuid;
        _propertiesByCharacteristic[characteristicUuid] = characteristic
            .properties
            .toSet();
      }
    }

    final missingCharacteristics = requiredCharacteristics
        .where((uuid) => !serviceByCharacteristic.containsKey(uuid))
        .toList();
    if (missingCharacteristics.isNotEmpty) {
      final discovered = services
          .map(
            (service) =>
                '${service.uuid} [${service.characteristics.map((c) => c.uuid).join(', ')}]',
          )
          .join('; ');
      throw PrinterException(
        'Erforderliche Drucker-Characteristics fehlen: '
        '${missingCharacteristics.join(', ')}. Gefundene GATT-Services: '
        '${discovered.isEmpty ? 'keine' : discovered}',
      );
    }

    return serviceByCharacteristic;
  }

  String _serviceFor(String characteristicUuid) {
    final serviceUuid =
        _serviceByCharacteristic[characteristicUuid.toLowerCase()];
    if (serviceUuid == null) {
      throw PrinterException(
        'Kein GATT-Service für Characteristic $characteristicUuid ermittelt.',
      );
    }
    return serviceUuid;
  }

  bool _writeWithoutResponseFor(String characteristicUuid) {
    final properties =
        _propertiesByCharacteristic[characteristicUuid.toLowerCase()];
    if (properties == null) {
      throw PrinterException(
        'GATT-Properties für Characteristic $characteristicUuid fehlen.',
      );
    }

    // The Python reference uses response=False for both printer write
    // characteristics. Prefer that mode when the printer advertises it.
    if (properties.contains(CharacteristicProperty.writeWithoutResponse)) {
      return true;
    }
    if (properties.contains(CharacteristicProperty.write)) return false;

    final supported = properties.map((property) => property.name).join(', ');
    throw PrinterException(
      'Characteristic $characteristicUuid unterstützt keinen Schreibmodus. '
      'GATT-Properties: ${supported.isEmpty ? 'keine' : supported}.',
    );
  }

  String _describeBleError(Object error) {
    if (error is UniversalBleException) {
      final details = error.details;
      final detailsText = details == null ? '' : ' (Details: $details)';
      return '${error.code}: ${error.message}$detailsText';
    }
    return error.toString();
  }

  /// Disconnects from the currently connected printer.
  Future<void> disconnect() async {
    final deviceId = _connectedDeviceId;
    if (deviceId == null) return;
    _isDisconnecting = true;
    try {
      await UniversalBle.disconnect(deviceId);
    } finally {
      _isDisconnecting = false;
      if (_connectedDeviceId == deviceId) _clearConnectionState();
    }
  }

  void _clearConnectionState() {
    if (!_connectionLost.isCompleted) _connectionLost.complete();
    _connectedDeviceId = null;
    _responses.clear();
    _serviceByCharacteristic.clear();
    _propertiesByCharacteristic.clear();
  }

  // ─── Print Job ───────────────────────────────────────────────────────────

  /// Executes a full print job for the given [imageData] (1-bit packed bytes).
  ///
  /// [imageHeight] must equal the number of pixel rows in [imageData].
  /// [onProgress] receives values from 0.0 to 1.0.
  ///
  /// Throws on any protocol error or timeout.
  Future<void> printImage({
    required Uint8List imageData,
    required int imageHeight,
    void Function(double)? onProgress,
  }) async {
    _assertConnected();
    if (imageHeight <= 0 || imageHeight > 0xFFFF) {
      throw PrinterException(
        'Ungültige Bildhöhe $imageHeight; erwartet wird 1 bis 65535 Pixel.',
      );
    }
    final expectedDataLength = imageHeight * BleConstants.printerWidthBytes;
    if (imageData.length != expectedDataLength) {
      throw PrinterException(
        'Bilddatenlänge passt nicht zur Druckgröße: '
        '${imageData.length} Byte erhalten, $expectedDataLength Byte '
        'für $imageHeight Zeilen erwartet.',
      );
    }

    // 1. Setup sequence: B1 → A2 → A1 → wait for A1 response.
    await _sendControl(CommandBuilder.initPrint);
    await _sendControl(CommandBuilder.setupA2);
    await _sendControl(CommandBuilder.queryStatus);
    final a1Payload = await _waitForResponse(
      BleConstants.cmdPrinterStatus,
      BleConstants.a1ResponseTimeout,
    );
    if (!ResponseParser.isA1Ok(a1Payload)) {
      throw PrinterException('Drucker meldet Fehler (A1 Status).');
    }

    // 2. Print request: A2 → A9 → wait for A9 response.
    await _sendControl(CommandBuilder.setupA2);
    await _sendControl(CommandBuilder.printRequest(imageHeight));
    final a9Payload = await _waitForResponse(
      BleConstants.cmdPrintRequest,
      BleConstants.a9ResponseTimeout,
    );
    if (!ResponseParser.isA9Ok(a9Payload)) {
      throw PrinterException('Drucker lehnt Druckauftrag ab (A9 Status).');
    }

    // 3. Send raw image data in 20-byte chunks over AE03.
    final total = imageData.length;
    for (var i = 0; i < total; i += BleConstants.maxDataChunkBytes) {
      final end = (i + BleConstants.maxDataChunkBytes).clamp(0, total);
      await _sendData(imageData.sublist(i, end));
      onProgress?.call(i / total);
    }
    onProgress?.call(1.0);

    // 4. End print → wait for AA (print complete) notification.
    _responses.remove(BleConstants.notifyPrintComplete);
    await _sendControl(CommandBuilder.endPrint);

    final printTimeout = Duration(
      seconds:
          BleConstants.aaMinResponseTimeout.inSeconds +
          (imageHeight / BleConstants.printerLinesPerSecond).ceil(),
    );
    // AA payload is currently unused but the wait ensures the job finished.
    await _waitForResponse(BleConstants.notifyPrintComplete, printTimeout);
  }

  /// Feeds [lines] blank lines of paper.
  Future<void> feedPaper({
    required int lines,
    void Function(double)? onProgress,
  }) async {
    _assertConnected();

    var remaining = lines;
    var chunk = 0;
    final totalChunks = (lines / BleConstants.maxFeedChunkHeight).ceil();

    while (remaining > 0) {
      final chunkLines = remaining.clamp(0, BleConstants.maxFeedChunkHeight);
      final blankData = Uint8List(
        BleConstants.printerWidthBytes * chunkLines,
      ); // all zeros

      await printImage(imageData: blankData, imageHeight: chunkLines);
      remaining -= chunkLines;
      chunk++;
      onProgress?.call(chunk / totalChunks);

      if (remaining > 0) {
        await Future.delayed(BleConstants.betweenJobsDelay);
      }
    }
  }

  // ─── Internal helpers ────────────────────────────────────────────────────

  void _assertConnected() {
    if (_connectedDeviceId == null) {
      throw PrinterException('Kein Drucker verbunden.');
    }
  }

  Future<void> _sendControl(Uint8List command) async {
    await _writeCharacteristic(BleConstants.controlWriteUuid, command);
    await Future.delayed(BleConstants.interCommandDelay);
  }

  Future<void> _sendData(Uint8List chunk) async {
    await _writeCharacteristic(BleConstants.dataWriteUuid, chunk);
  }

  Future<void> _writeCharacteristic(
    String characteristicUuid,
    Uint8List value,
  ) async {
    final withoutResponse = _writeWithoutResponseFor(characteristicUuid);
    try {
      await UniversalBle.write(
        _connectedDeviceId!,
        _serviceFor(characteristicUuid),
        characteristicUuid,
        value,
        withoutResponse: withoutResponse,
      ).timeout(BleConstants.writeTimeout);
    } on TimeoutException {
      throw PrinterException(
        'Schreiben an Characteristic $characteristicUuid hat zu lange gedauert.',
      );
    } catch (error) {
      final mode = withoutResponse ? 'ohne Antwort' : 'mit Antwort';
      final cause = error is PrinterException
          ? error.message
          : _describeBleError(error);
      throw PrinterException(
        'Schreiben an Characteristic $characteristicUuid ($mode) '
        'fehlgeschlagen: $cause',
      );
    }
  }

  Future<Uint8List> _waitForResponse(int commandId, Duration timeout) async {
    // Clear any stale response for this command.
    _responses.remove(commandId);

    try {
      final didReceiveResponse = await Future.any<bool>([
        _notifyCtrl.stream
            .where((event) => event.$1 == commandId)
            .first
            .then((_) => true),
        _connectionLost.future.then((_) => false),
      ]).timeout(timeout);
      if (!didReceiveResponse) {
        throw const PrinterException(
          'Bluetooth-Verbindung wurde während des Druckauftrags getrennt.',
        );
      }
    } on TimeoutException {
      throw PrinterException(
        'Timeout beim Warten auf Befehl 0x${commandId.toRadixString(16).toUpperCase()}.',
      );
    }

    final payload = _responses[commandId];
    if (payload == null) {
      throw PrinterException(
        'Ungültige Antwort für Befehl 0x${commandId.toRadixString(16).toUpperCase()}.',
      );
    }
    return payload;
  }

  void dispose() {
    _clearConnectionState();
    _notifyCtrl.close();
  }
}

/// Thrown when the printer protocol encounters an error.
class PrinterException implements Exception {
  const PrinterException(this.message);
  final String message;
  @override
  String toString() => 'PrinterException: $message';
}

// ─── Riverpod Provider ──────────────────────────────────────────────────────

final printerServiceProvider = Provider<PrinterService>((ref) {
  final service = PrinterService();
  ref.onDispose(service.dispose);
  return service;
});
