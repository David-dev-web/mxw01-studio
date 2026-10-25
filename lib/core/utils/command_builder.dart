import 'dart:typed_data';

import '../constants/ble_constants.dart';
import '../utils/crc8.dart';

/// Builds raw BLE command packets for the MXW01 protocol.
///
/// Two variants exist (mirroring the Python source):
///  - [createWithCrc]  – includes a real CRC-8 byte + 0xFF footer.
///  - [createSimple]   – uses 0x00 placeholders for CRC and footer.
///
/// Packet layout:
/// ```
/// [ 0x22 | 0x21 | cmdId | 0x00 | lenL | lenH | ...data... | crc | end ]
/// ```
class CommandBuilder {
  CommandBuilder._();

  /// Creates a command packet with a valid CRC-8 checksum and 0xFF footer.
  ///
  /// Used for: B1, A2, A1.
  static Uint8List createWithCrc(int commandId, List<int> data) {
    final payload = Uint8List.fromList(data);
    final crc = Crc8.calculate(payload);
    final lenBytes = _uint16Le(payload.length);
    return Uint8List.fromList([
      BleConstants.packetMagic0,
      BleConstants.packetMagic1,
      commandId,
      0x00,
      lenBytes[0],
      lenBytes[1],
      ...payload,
      crc,
      0xFF,
    ]);
  }

  /// Creates a command packet with 0x00 CRC and footer placeholders.
  ///
  /// Used for: A9, AD.
  static Uint8List createSimple(int commandId, List<int> data) {
    final payload = Uint8List.fromList(data);
    final lenBytes = _uint16Le(payload.length);
    return Uint8List.fromList([
      BleConstants.packetMagic0,
      BleConstants.packetMagic1,
      commandId,
      0x00,
      lenBytes[0],
      lenBytes[1],
      ...payload,
      0x00,
      0x00,
    ]);
  }

  // ─── Pre-built commands ──────────────────────────────────────────────────

  /// B1 – initiate print session.
  static Uint8List get initPrint =>
      createWithCrc(BleConstants.cmdInitPrint, BleConstants.payloadB1Init);

  /// A2 – unknown setup command (always sent with 0x5D).
  static Uint8List get setupA2 =>
      createWithCrc(BleConstants.cmdSetupA2, BleConstants.payloadA2Setup);

  /// A1 – request printer status.
  static Uint8List get queryStatus =>
      createWithCrc(BleConstants.cmdPrinterStatus, BleConstants.payloadA1Query);

  /// A9 – announce print dimensions.
  ///
  /// [imageHeight] is the number of pixel rows; width is always the fixed
  /// [BleConstants.printerWidthBytes].
  static Uint8List printRequest(int imageHeight) {
    final data = [
      ..._uint16Le(imageHeight),
      ..._uint16Le(BleConstants.printerWidthBytes),
    ];
    return createSimple(BleConstants.cmdPrintRequest, data);
  }

  /// AD – signal end of print data.
  static Uint8List get endPrint =>
      createSimple(BleConstants.cmdEndPrint, BleConstants.payloadAdEnd);

  // ─── Helpers ─────────────────────────────────────────────────────────────

  static List<int> _uint16Le(int value) => [value & 0xFF, (value >> 8) & 0xFF];
}

/// Parses raw notification packets received from the printer.
class ResponseParser {
  ResponseParser._();

  /// Parses [data] and returns (commandId, payload).
  ///
  /// Returns `null` for both if the packet is invalid or too short.
  static ({int? commandId, Uint8List? payload}) parse(Uint8List data) {
    if (data.length < BleConstants.minResponseLength) {
      return (commandId: null, payload: null);
    }
    if (data[0] != BleConstants.packetMagic0 ||
        data[1] != BleConstants.packetMagic1) {
      return (commandId: null, payload: null);
    }
    final commandId = data[2];
    final payloadLen = data[4] | (data[5] << 8);
    if (data.length < 6 + payloadLen) {
      return (commandId: commandId, payload: null);
    }
    final payload = data.sublist(6, 6 + payloadLen);
    return (commandId: commandId, payload: Uint8List.fromList(payload));
  }

  /// Checks the A1 response: returns true if the printer reports "ready".
  static bool isA1Ok(Uint8List payload) {
    if (payload.length <= BleConstants.a1StatusByteIndex) return false;
    return payload[BleConstants.a1StatusByteIndex] == 0;
  }

  /// Checks the A9 response: returns true if the print request was accepted.
  static bool isA9Ok(Uint8List payload) {
    if (payload.isEmpty) return false;
    return payload[BleConstants.a9StatusByteIndex] == 0;
  }
}
