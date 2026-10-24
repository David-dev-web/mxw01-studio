/// Represents a discovered BLE device during scanning.
class PrinterDevice {
  const PrinterDevice({
    required this.deviceId,
    required this.name,
    required this.rssi,
  });

  final String deviceId;
  final String name;
  final int rssi;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PrinterDevice && deviceId == other.deviceId;

  @override
  int get hashCode => deviceId.hashCode;

  PrinterDevice copyWith({String? name, int? rssi}) => PrinterDevice(
    deviceId: deviceId,
    name: name ?? this.name,
    rssi: rssi ?? this.rssi,
  );
}

/// Connection and operational status of the printer.
enum PrinterStatus {
  /// No device selected or connection not attempted.
  disconnected,

  /// Currently attempting to connect.
  connecting,

  /// Connected and ready to receive commands.
  ready,

  /// Printer is busy processing a print job.
  printing,

  /// Printer is feeding paper.
  feeding,

  /// An error occurred.
  error,
}

extension PrinterStatusX on PrinterStatus {
  String get label {
    return switch (this) {
      PrinterStatus.disconnected => 'Getrennt',
      PrinterStatus.connecting => 'Verbinde …',
      PrinterStatus.ready => 'Bereit',
      PrinterStatus.printing => 'Druckt …',
      PrinterStatus.feeding => 'Papiervorschub …',
      PrinterStatus.error => 'Fehler',
    };
  }

  bool get isConnected =>
      this == PrinterStatus.ready ||
      this == PrinterStatus.printing ||
      this == PrinterStatus.feeding;
}

/// Immutable state held by [PrinterNotifier].
class PrinterState {
  const PrinterState({
    this.connectedDevice,
    this.status = PrinterStatus.disconnected,
    this.errorMessage,
    this.printProgressPercent,
  });

  final PrinterDevice? connectedDevice;
  final PrinterStatus status;
  final String? errorMessage;

  /// Null when not printing; 0‥100 during a job.
  final double? printProgressPercent;

  PrinterState copyWith({
    PrinterDevice? connectedDevice,
    bool clearDevice = false,
    PrinterStatus? status,
    String? errorMessage,
    bool clearError = false,
    double? printProgressPercent,
    bool clearProgress = false,
  }) {
    return PrinterState(
      connectedDevice:
          clearDevice ? null : (connectedDevice ?? this.connectedDevice),
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      printProgressPercent:
          clearProgress
              ? null
              : (printProgressPercent ?? this.printProgressPercent),
    );
  }
}

/// Immutable state held by [BleNotifier].
class BleState {
  const BleState({
    this.isScanning = false,
    this.discoveredDevices = const [],
    this.errorMessage,
  });

  final bool isScanning;
  final List<PrinterDevice> discoveredDevices;
  final String? errorMessage;

  BleState copyWith({
    bool? isScanning,
    List<PrinterDevice>? discoveredDevices,
    String? errorMessage,
    bool clearError = false,
  }) {
    return BleState(
      isScanning: isScanning ?? this.isScanning,
      discoveredDevices: discoveredDevices ?? this.discoveredDevices,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
