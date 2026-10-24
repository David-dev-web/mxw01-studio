/// CRC-8 / Dallas Maxim checksum (polynomial 0x07).
///
/// Ported directly from [crc8_update] and [calculate_crc8] in MXW01print.py.
class Crc8 {
  Crc8._();

  /// Calculates the CRC-8 checksum over [data].
  static int calculate(List<int> data) {
    var crc = 0x00;
    for (final byte in data) {
      crc ^= byte & 0xFF;
      for (var i = 0; i < 8; i++) {
        if (crc & 0x80 != 0) {
          crc = ((crc << 1) ^ 0x07) & 0xFF;
        } else {
          crc = (crc << 1) & 0xFF;
        }
      }
    }
    return crc;
  }
}
