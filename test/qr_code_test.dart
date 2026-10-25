import 'package:flutter_test/flutter_test.dart';
import 'package:mxw01_studio/ui/screens/studio/qr_design_editor.dart';

void main() {
  test('text and URLs preserve their content after trimming', () {
    expect(
      buildQrPayload(type: QrContentType.text, value: '  Hallo MXW01  '),
      'Hallo MXW01',
    );
    expect(
      buildQrPayload(type: QrContentType.url, value: ' https://example.org '),
      'https://example.org',
    );
  });

  test(
    'WLAN QR payload escapes reserved characters and supports open networks',
    () {
      expect(
        buildQrPayload(
          type: QrContentType.wifi,
          value: '',
          networkName: 'Lab;Guest',
          password: r'a,b:c\d',
        ),
        r'WIFI:T:WPA;S:Lab\;Guest;P:a\,b\:c\\d;;',
      );
      expect(
        buildQrPayload(
          type: QrContentType.wifi,
          value: '',
          networkName: 'Free Wi-Fi',
          security: 'Open',
          hidden: true,
        ),
        'WIFI:T:nopass;S:Free Wi-Fi;H:true;;',
      );
    },
  );
}
