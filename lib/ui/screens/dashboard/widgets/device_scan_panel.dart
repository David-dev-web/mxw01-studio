import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/models.dart';
import '../../../../providers/ble_provider.dart';
import '../../../../providers/printer_provider.dart';
import '../../../widgets/glass_surface.dart';

/// BLE device discovery panel with scan button and device list.
class DeviceScanPanel extends ConsumerWidget {
  const DeviceScanPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bleState = ref.watch(bleProvider);
    final printerState = ref.watch(
      printerProvider.select(
        (printer) => (
          deviceId: printer.connectedDevice?.deviceId,
          status: printer.status,
        ),
      ),
    );
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 400;

    return GlassSurface(
      borderRadius: compact ? 18 : 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Panel Header ──
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 20,
              compact ? 14 : 20,
              compact ? 14 : 20,
              0,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.bluetooth_searching,
                  color: scheme.primary,
                  size: 20,
                ),
                SizedBox(width: compact ? 7 : 10),
                Text(
                  'Gerätesuche',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const Spacer(),
                _ScanButton(isScanning: bleState.isScanning),
              ],
            ),
          ),

          // ── Scan progress indicator ──
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            child: bleState.isScanning
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: const LinearProgressIndicator(minHeight: 2),
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          SizedBox(height: compact ? 8 : 12),

          // ── Device list ──
          if (bleState.discoveredDevices.isEmpty)
            _EmptyState(isScanning: bleState.isScanning, scheme: scheme)
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              itemCount: bleState.discoveredDevices.length,
              separatorBuilder: (_, index) => const SizedBox(height: 4),
              itemBuilder: (context, i) {
                final device = bleState.discoveredDevices[i];
                final isConnected =
                    printerState.deviceId == device.deviceId &&
                    printerState.status.isConnected;
                return _DeviceTile(
                  device: device,
                  isConnected: isConnected,
                  isConnecting:
                      printerState.deviceId == device.deviceId &&
                      printerState.status == PrinterStatus.connecting,
                );
              },
            ),

          // ── Error message ──
          if (bleState.errorMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Text(
                bleState.errorMessage!,
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

class _ScanButton extends ConsumerWidget {
  const _ScanButton({required this.isScanning});
  final bool isScanning;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: isScanning
          ? OutlinedButton.icon(
              key: const ValueKey('stop'),
              onPressed: () => ref.read(bleProvider.notifier).stopScan(),
              icon: const Icon(Icons.stop_circle_outlined, size: 16),
              label: const Text('Stopp'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                side: BorderSide(
                  color: Theme.of(
                    context,
                  ).colorScheme.error.withValues(alpha: 0.5),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                textStyle: const TextStyle(fontSize: 12),
              ),
            )
          : FilledButton.icon(
              key: const ValueKey('scan'),
              onPressed: () => ref.read(bleProvider.notifier).startScan(),
              icon: const Icon(Icons.search, size: 16),
              label: const Text('Suchen'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                textStyle: const TextStyle(fontSize: 12),
              ),
            ),
    );
  }
}

class _DeviceTile extends ConsumerWidget {
  const _DeviceTile({
    required this.device,
    required this.isConnected,
    required this.isConnecting,
  });
  final PrinterDevice device;
  final bool isConnected;
  final bool isConnecting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;

    final Color tileColor;
    final Color borderColor;
    if (isConnected) {
      tileColor = const Color(0xFF4CAF50).withValues(alpha: 0.1);
      borderColor = const Color(0xFF4CAF50).withValues(alpha: 0.3);
    } else if (isConnecting) {
      tileColor = scheme.primaryContainer.withValues(alpha: 0.15);
      borderColor = scheme.primary.withValues(alpha: 0.3);
    } else {
      tileColor = scheme.surfaceContainerHighest.withValues(alpha: 0.3);
      borderColor = Colors.transparent;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: tileColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: _RssiIcon(rssi: device.rssi, scheme: scheme),
        title: Text(
          device.name,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          device.deviceId,
          style: TextStyle(
            fontSize: 11,
            color: scheme.onSurfaceVariant,
            fontFamily: 'monospace',
          ),
        ),
        trailing: _ConnectTrailing(
          isConnected: isConnected,
          isConnecting: isConnecting,
          device: device,
          scheme: scheme,
        ),
      ),
    );
  }
}

class _RssiIcon extends StatelessWidget {
  const _RssiIcon({required this.rssi, required this.scheme});
  final int rssi;
  final ColorScheme scheme;

  Color get _color {
    if (rssi > -60) return const Color(0xFF4CAF50);
    if (rssi > -80) return const Color(0xFFFFC107);
    return scheme.error;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.signal_cellular_alt, color: _color, size: 18),
          Text('${rssi}dB', style: TextStyle(fontSize: 8, color: _color)),
        ],
      ),
    );
  }
}

class _ConnectTrailing extends ConsumerWidget {
  const _ConnectTrailing({
    required this.isConnected,
    required this.isConnecting,
    required this.device,
    required this.scheme,
  });
  final bool isConnected;
  final bool isConnecting;
  final PrinterDevice device;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isConnecting) {
      return SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: scheme.primary),
      );
    }
    if (isConnected) {
      return Chip(
        label: const Text('Verbunden', style: TextStyle(fontSize: 11)),
        backgroundColor: const Color(0xFF4CAF50).withValues(alpha: 0.15),
        side: const BorderSide(color: Color(0xFF4CAF50), width: 0.5),
        padding: EdgeInsets.zero,
        labelPadding: const EdgeInsets.symmetric(horizontal: 8),
      );
    }
    return TextButton(
      onPressed: () => ref.read(printerProvider.notifier).connect(device),
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      child: const Text('Verbinden'),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isScanning, required this.scheme});
  final bool isScanning;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        children: [
          Icon(
            isScanning ? Icons.radar : Icons.bluetooth_disabled,
            size: 40,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 8),
          Text(
            isScanning ? 'Suche nach MXW-Druckern …' : 'Keine Geräte gefunden.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          if (!isScanning) ...[
            const SizedBox(height: 4),
            Text(
              'Drucker einschalten und „Suchen" drücken.',
              style: TextStyle(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                fontSize: 11,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
