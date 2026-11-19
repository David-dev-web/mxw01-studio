import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:qr_flutter/qr_flutter.dart';

enum QrContentType { url, text, wifi }

String buildQrPayload({
  required QrContentType type,
  required String value,
  String networkName = '',
  String password = '',
  String security = 'WPA',
  bool hidden = false,
}) {
  if (type != QrContentType.wifi) return value.trim();
  String escapeWifi(String input) => input.replaceAllMapped(
    RegExp(r'([\\;,:\"])'),
    (match) => '\\${match[0]}',
  );
  final securityType = security == 'Open' ? 'nopass' : security;
  final passwordField = security == 'Open' ? '' : 'P:${escapeWifi(password)};';
  return 'WIFI:T:$securityType;S:${escapeWifi(networkName)};$passwordField${hidden ? 'H:true;' : ''};';
}

class QrDesignEditor extends StatefulWidget {
  const QrDesignEditor({
    super.key,
    required this.onPrint,
    required this.onSaveTemplate,
  });

  final ValueChanged<Uint8List> onPrint;
  final ValueChanged<Uint8List> onSaveTemplate;

  @override
  State<QrDesignEditor> createState() => _QrDesignEditorState();
}

class _QrDesignEditorState extends State<QrDesignEditor> {
  static const _maxPayloadLength = 1024;
  QrContentType _type = QrContentType.url;
  final _valueController = TextEditingController();
  final _networkController = TextEditingController();
  final _passwordController = TextEditingController();
  String _security = 'WPA';
  bool _hidden = false;
  bool _rendering = false;

  @override
  void dispose() {
    _valueController.dispose();
    _networkController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String get _payload => buildQrPayload(
    type: _type,
    value: _valueController.text,
    networkName: _networkController.text,
    password: _passwordController.text,
    security: _security,
    hidden: _hidden,
  );

  bool get _hasValidData =>
      _payload.isNotEmpty &&
      _payload.length <= _maxPayloadLength &&
      (_type != QrContentType.wifi ||
          _networkController.text.trim().isNotEmpty);

  Future<void> _exportQr({required bool saveTemplate}) async {
    final payload = _payload;
    if (!_hasValidData || _rendering) return;
    setState(() => _rendering = true);
    try {
      final painter = QrPainter(
        data: payload,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        gapless: true,
      );
      final qrBytes = await painter.toImageData(320);
      if (qrBytes == null || !mounted) return;
      final qr = img.decodeImage(qrBytes.buffer.asUint8List());
      if (qr == null) return;
      const canvasSize = 384;
      const quietZone = 32;
      final canvas = img.Image(
        width: canvasSize,
        height: canvasSize,
        numChannels: 3,
      );
      img.fill(canvas, color: img.ColorUint8.rgb(255, 255, 255));
      img.compositeImage(canvas, qr, dstX: quietZone, dstY: quietZone);
      final pngBytes = Uint8List.fromList(img.encodePng(canvas));
      if (saveTemplate) {
        widget.onSaveTemplate(pngBytes);
      } else {
        widget.onPrint(pngBytes);
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('QR-Code konnte nicht erzeugt werden: $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _rendering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payload = _payload;
    final hasData = _hasValidData;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<QrContentType>(
          segments: const [
            ButtonSegment(value: QrContentType.url, label: Text('Webseite')),
            ButtonSegment(value: QrContentType.text, label: Text('Text')),
            ButtonSegment(value: QrContentType.wifi, label: Text('WLAN')),
          ],
          selected: {_type},
          onSelectionChanged: (selection) =>
              setState(() => _type = selection.first),
        ),
        const SizedBox(height: 12),
        if (_type == QrContentType.wifi) ...[
          TextField(
            controller: _networkController,
            maxLength: 64,
            decoration: const InputDecoration(labelText: 'WLAN-Name (SSID)'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _security,
            decoration: const InputDecoration(labelText: 'Sicherheit'),
            items: const [
              DropdownMenuItem(value: 'WPA', child: Text('WPA / WPA2 / WPA3')),
              DropdownMenuItem(value: 'WEP', child: Text('WEP')),
              DropdownMenuItem(value: 'Open', child: Text('Offenes Netzwerk')),
            ],
            onChanged: (value) => setState(() => _security = value ?? 'WPA'),
          ),
          if (_security != 'Open') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _passwordController,
              maxLength: 128,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'WLAN-Passwort'),
              onChanged: (_) => setState(() {}),
            ),
          ],
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Verstecktes Netzwerk'),
            value: _hidden,
            onChanged: (value) => setState(() => _hidden = value),
          ),
        ] else
          TextField(
            controller: _valueController,
            minLines: 1,
            maxLines: 4,
            maxLength: _maxPayloadLength,
            decoration: InputDecoration(
              labelText: _type == QrContentType.url ? 'Webadresse' : 'QR-Text',
              hintText: _type == QrContentType.url
                  ? 'https://example.org'
                  : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
        const SizedBox(height: 16),
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: hasData
                ? QrImageView(
                    data: payload,
                    version: QrVersions.auto,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    size: 224,
                    padding: const EdgeInsets.all(8),
                    backgroundColor: Colors.white,
                    semanticsLabel: _type == QrContentType.wifi
                        ? 'WLAN-QR-Code für ${_networkController.text}'
                        : 'QR-Code für ${_type.name}: $payload',
                    errorStateBuilder: (context, error) => SizedBox(
                      width: 224,
                      height: 224,
                      child: Center(
                        child: Text(
                          'Inhalt ist zu lang für einen QR-Code.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox(
                    width: 224,
                    height: 224,
                    child: Center(child: Text('QR-Inhalt eingeben')),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: !hasData || _rendering
                    ? null
                    : () => _exportQr(saveTemplate: false),
                icon: _rendering
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.qr_code_2),
                label: const Text('QR-Code drucken'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: !hasData || _rendering
                    ? null
                    : () => _exportQr(saveTemplate: true),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Vorlage speichern'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
