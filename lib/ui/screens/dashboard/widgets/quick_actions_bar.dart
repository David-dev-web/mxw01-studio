import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/models/models.dart';
import '../../../../providers/printer_provider.dart';
import '../../../widgets/glass_surface.dart';

/// Quick-action buttons for common printer operations.
class QuickActionsBar extends ConsumerWidget {
  const QuickActionsBar({super.key});

  static const _defaultFeedLines = 40;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(printerProvider.select((s) => s.status));
    final isReady = status == PrinterStatus.ready;
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 400;

    return GlassSurface(
      borderRadius: compact ? 18 : 22,
      padding: EdgeInsets.all(compact ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flash_on, color: scheme.tertiary, size: 20),
              const SizedBox(width: 10),
              Text(
                'Schnellaktionen',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ActionChip(
                icon: Icons.article_outlined,
                label: 'Papiervorschub',
                enabled: isReady,
                color: scheme.tertiary,
                onTap: () => ref
                    .read(printerProvider.notifier)
                    .feedPaper(_defaultFeedLines),
              ),
              _ActionChip(
                icon: Icons.print_outlined,
                label: 'Testdruck',
                enabled: isReady,
                color: scheme.primary,
                onTap: () => _showTestPrintDialog(context, ref),
              ),
              _ActionChip(
                icon: Icons.info_outline,
                label: 'Druckerinfo',
                enabled: isReady,
                color: scheme.secondary,
                onTap: () => _showPrinterInfo(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showTestPrintDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Testdruck'),
        content: const Text(
          'Ein kleines Schwarzweiß-Testmuster (384 × 64 Pixel) drucken?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              final succeeded = await ref
                  .read(printerProvider.notifier)
                  .printTestPattern();
              if (!context.mounted) return;

              final printerState = ref.read(printerProvider);
              final message = succeeded
                  ? 'Testmuster erfolgreich gedruckt.'
                  : printerState.errorMessage ??
                        'Testdruck konnte nicht gestartet werden.';
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(message)));
            },
            child: const Text('Senden'),
          ),
        ],
      ),
    );
  }

  void _showPrinterInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('MXW01 Drucker-Info'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Druckerbreite: 384 Pixel (48 Byte/Zeile)'),
            SizedBox(height: 4),
            Text('Farben: 1-Bit Schwarzweiß'),
            SizedBox(height: 4),
            Text('Protokoll: MXW01 / FunPrint BLE'),
            SizedBox(height: 4),
            Text('BLE Daten-Chunk: max. 20 Byte'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Schließen'),
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: enabled ? 1.0 : 0.35,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: enabled
                ? color.withValues(alpha: 0.1)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: enabled
                  ? color.withValues(alpha: 0.3)
                  : Colors.white.withValues(alpha: 0.08),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: enabled ? color : Colors.grey),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: enabled ? color : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
