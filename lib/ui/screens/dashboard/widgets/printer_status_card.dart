import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/models.dart';
import '../../../../providers/printer_provider.dart';

/// Animated card showing the current printer connection status.
class PrinterStatusCard extends ConsumerWidget {
  const PrinterStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(
      printerProvider.select(
        (printer) => (
          status: printer.status,
          device: printer.connectedDevice,
          error: printer.errorMessage,
        ),
      ),
    );
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final compact = MediaQuery.sizeOf(context).width < 400;

    final borderRadius = BorderRadius.circular(compact ? 18 : 22);

    return ClipRRect(
      borderRadius: borderRadius,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _gradientColors(state.status, scheme, isDark),
          ),
          borderRadius: borderRadius,
          border: Border.all(color: scheme.onSurface.withValues(alpha: 0.14)),
          boxShadow: [
            BoxShadow(
              color: _statusColor(state.status, scheme).withValues(alpha: 0.04),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header row ──
              Row(
                children: [
                  _StatusIcon(status: state.status, scheme: scheme),
                  SizedBox(width: compact ? 10 : 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.device?.name ?? 'Kein Drucker',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          state.status.label,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: _statusColor(state.status, scheme),
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (state.status.isConnected)
                    _DisconnectButton(scheme: scheme),
                ],
              ),

              // ── Device ID ──
              if (state.device != null) ...[
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),
                _InfoRow(
                  icon: Icons.bluetooth,
                  label: 'Geräte-ID',
                  value: state.device!.deviceId,
                  scheme: scheme,
                ),
              ],

              // ── Error message ──
              if (state.error != null) ...[
                const SizedBox(height: 12),
                _ErrorBanner(message: state.error!, scheme: scheme),
              ],

              const _PrintProgressSection(),
            ],
          ),
        ),
      ),
    );
  }

  List<Color> _gradientColors(
    PrinterStatus status,
    ColorScheme scheme,
    bool isDark,
  ) {
    final reflection = Colors.white.withValues(alpha: isDark ? 0.04 : 0.16);
    if (status.isConnected) {
      return [
        reflection,
        scheme.primaryContainer.withValues(alpha: 0.14),
        scheme.primary.withValues(alpha: 0.04),
      ];
    }
    return [
      reflection,
      scheme.surfaceContainerHighest.withValues(alpha: 0.28),
      scheme.surface.withValues(alpha: 0.12),
    ];
  }

  Color _statusColor(PrinterStatus status, ColorScheme scheme) {
    return switch (status) {
      PrinterStatus.ready => const Color(0xFF4CAF50),
      PrinterStatus.connecting => scheme.primary,
      PrinterStatus.printing || PrinterStatus.feeding => scheme.tertiary,
      PrinterStatus.error => scheme.error,
      PrinterStatus.disconnected => scheme.onSurfaceVariant,
    };
  }
}

// ─── Sub-widgets ─────────────────────────────────────────────────────────────

class _StatusIcon extends StatefulWidget {
  const _StatusIcon({required this.status, required this.scheme});
  final PrinterStatus status;
  final ColorScheme scheme;

  @override
  State<_StatusIcon> createState() => _StatusIconState();
}

class _StatusIconState extends State<_StatusIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _pulse = Tween<double>(
      begin: 0.7,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _StatusIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status &&
        _shouldPulse &&
        !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!_shouldPulse && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  bool get _shouldPulse =>
      widget.status == PrinterStatus.connecting ||
      widget.status == PrinterStatus.printing ||
      widget.status == PrinterStatus.feeding;

  Color get _color => switch (widget.status) {
    PrinterStatus.ready => const Color(0xFF4CAF50),
    PrinterStatus.connecting => widget.scheme.primary,
    PrinterStatus.printing || PrinterStatus.feeding => widget.scheme.tertiary,
    PrinterStatus.error => widget.scheme.error,
    PrinterStatus.disconnected => widget.scheme.onSurfaceVariant,
  };

  IconData get _icon => switch (widget.status) {
    PrinterStatus.disconnected => Icons.print_disabled_outlined,
    PrinterStatus.connecting => Icons.bluetooth_searching,
    PrinterStatus.ready => Icons.print_outlined,
    PrinterStatus.printing => Icons.print,
    PrinterStatus.feeding => Icons.article_outlined,
    PrinterStatus.error => Icons.error_outline,
  };

  @override
  Widget build(BuildContext context) {
    Widget icon = Container(
      width: MediaQuery.sizeOf(context).width < 400 ? 44 : 52,
      height: MediaQuery.sizeOf(context).width < 400 ? 44 : 52,
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _color.withValues(alpha: 0.3), width: 1),
      ),
      child: Icon(_icon, color: _color, size: 26),
    );

    if (_shouldPulse && !MediaQuery.disableAnimationsOf(context)) {
      if (!_ctrl.isAnimating) _ctrl.repeat(reverse: true);
      icon = AnimatedBuilder(
        animation: _pulse,
        builder: (_, child) => Opacity(opacity: _pulse.value, child: child),
        child: icon,
      );
    } else if (_ctrl.isAnimating) {
      _ctrl.stop();
    }

    return icon;
  }
}

class _DisconnectButton extends ConsumerWidget {
  const _DisconnectButton({required this.scheme});
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      onPressed: () => ref.read(printerProvider.notifier).disconnect(),
      icon: const Icon(Icons.link_off, size: 16),
      label: const Text('Trennen'),
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.error,
        side: BorderSide(color: scheme.error.withValues(alpha: 0.4)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.scheme,
  });
  final IconData icon;
  final String label;
  final String value;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: scheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurface,
              fontFamily: 'monospace',
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.scheme});
  final String message;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: scheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrintProgressSection extends ConsumerWidget {
  const _PrintProgressSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final percent = ref.watch(
      printerProvider.select((printer) => printer.printProgressPercent),
    );
    if (percent == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: _PrintProgress(
        percent: percent,
        scheme: Theme.of(context).colorScheme,
      ),
    );
  }
}

class _PrintProgress extends StatelessWidget {
  const _PrintProgress({required this.percent, required this.scheme});
  final double percent;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Druckfortschritt',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            Text(
              '${percent.round()}%',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: percent / 100, minHeight: 6),
        ),
      ],
    );
  }
}
