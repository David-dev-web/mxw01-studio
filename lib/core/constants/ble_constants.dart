/// MXW01 characteristic UUIDs and printer protocol constants.
library;

class BleConstants {
  BleConstants._();

  // ─── GATT Service ──────────────────────────────────────────────────────────
  // The Python reference defines characteristic UUIDs but no service UUID.
  // Discover the service containing each characteristic after connecting.

  // ─── GATT Characteristics ──────────────────────────────────────────────────

  /// Write characteristic – send control commands (B1, A1, A2, A9, AD, ...).
  static const String controlWriteUuid = '0000ae01-0000-1000-8000-00805f9b34fb';

  /// Notify characteristic – receive status responses from the printer (A1, A9, AA, ...).
  static const String notifyUuid = '0000ae02-0000-1000-8000-00805f9b34fb';

  /// Write characteristic – send bulk image/feed data (raw 1-bit pixels).
  static const String dataWriteUuid = '0000ae03-0000-1000-8000-00805f9b34fb';

  // ─── Printer Hardware Specs ─────────────────────────────────────────────────

  /// The printer's fixed printable width in pixels.
  static const int printerWidthPixels = 384;

  /// Bytes per print row: 384 px / 8 bits = 48 bytes.
  static const int printerWidthBytes = printerWidthPixels ~/ 8;

  /// Maximum number of lines per feed command (hardware limit).
  static const int maxFeedChunkHeight = 256;

  // ─── BLE Transport Limits ───────────────────────────────────────────────────

  /// Maximum bytes per single BLE write on the data channel (MTU constraint).
  static const int maxDataChunkBytes = 20;

  // ─── Packet Header / Footer ─────────────────────────────────────────────────

  /// First byte of all command packets.
  static const int packetMagic0 = 0x22;

  /// Second byte of all command packets.
  static const int packetMagic1 = 0x21;

  // ─── Command IDs ────────────────────────────────────────────────────────────

  /// Command: Initiate print session / setup.
  static const int cmdInitPrint = 0xB1;

  /// Command: Unknown setup command (sent with payload [0x5D]).
  static const int cmdSetupA2 = 0xA2;

  /// Command: Query / respond to printer status.
  static const int cmdPrinterStatus = 0xA1;

  /// Command: Declare print dimensions (height + width in bytes).
  static const int cmdPrintRequest = 0xA9;

  /// Command: Signal end of print data.
  static const int cmdEndPrint = 0xAD;

  /// Notification: Print job completed.
  static const int notifyPrintComplete = 0xAA;

  // ─── Fixed Payloads ─────────────────────────────────────────────────────────

  /// Payload for the unknown A2 setup command.
  static const List<int> payloadA2Setup = [0x5D];

  /// Payload for the B1 init command.
  static const List<int> payloadB1Init = [0x00];

  /// Payload for the A1 status query.
  static const List<int> payloadA1Query = [0x00];

  /// Payload for the AD end-print command.
  static const List<int> payloadAdEnd = [0x00];

  // ─── Response Validation ────────────────────────────────────────────────────

  /// Minimum response packet length in bytes.
  static const int minResponseLength = 8;

  /// Byte index in A1 response payload that indicates printer readiness (0 = OK).
  static const int a1StatusByteIndex = 6;

  /// Byte index in A9 response payload that indicates print acceptance (0 = OK).
  static const int a9StatusByteIndex = 0;

  // ─── Timeouts ───────────────────────────────────────────────────────────────

  /// Timeout waiting for A1 printer-ready response.
  static const Duration a1ResponseTimeout = Duration(seconds: 7);

  /// Timeout waiting for A9 print-accepted response.
  static const Duration a9ResponseTimeout = Duration(seconds: 7);

  /// Minimum timeout waiting for AA print-complete notification.
  static const Duration aaMinResponseTimeout = Duration(seconds: 15);

  /// Bounds platform calls after a device disappears or the OS suspends BLE.
  static const Duration connectionTimeout = Duration(seconds: 15);
  static const Duration gattSetupTimeout = Duration(seconds: 12);
  static const Duration writeTimeout = Duration(seconds: 10);

  /// How many lines per second the printer feeds (rough estimate for dynamic timeout).
  static const double printerLinesPerSecond = 20.0;

  // ─── Device Discovery ───────────────────────────────────────────────────────

  /// Name fragment to identify the printer during BLE scan.
  static const String printerNameFragment = 'MXW';

  /// BLE scan duration.
  static const Duration scanDuration = Duration(seconds: 10);

  // ─── Delays ─────────────────────────────────────────────────────────────────

  /// Short inter-command delay to avoid overwhelming the printer buffer.
  static const Duration interCommandDelay = Duration(milliseconds: 10);

  /// Delay between separate print jobs.
  static const Duration betweenJobsDelay = Duration(seconds: 1);
}
