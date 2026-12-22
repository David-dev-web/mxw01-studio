import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/print_queue_provider.dart';

class PrintQueuePanel extends ConsumerWidget {
  const PrintQueuePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(printQueueProvider);
    if (items.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.queue, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Druckwarteschlange',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: ref
                      .read(printQueueProvider.notifier)
                      .clearFinished,
                  child: const Text('Fertige entfernen'),
                ),
              ],
            ),
            for (final item in items)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: _StatusIcon(status: item.status),
                title: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(_label(item.status)),
              ),
          ],
        ),
      ),
    );
  }

  String _label(PrintQueueStatus status) => switch (status) {
    PrintQueueStatus.pending => 'Wartet',
    PrintQueueStatus.processing => 'Wird übertragen',
    PrintQueueStatus.completed => 'Abgeschlossen',
    PrintQueueStatus.failed => 'Fehlgeschlagen',
  };
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.status});
  final PrintQueueStatus status;

  @override
  Widget build(BuildContext context) => switch (status) {
    PrintQueueStatus.pending => const Icon(Icons.schedule_outlined),
    PrintQueueStatus.processing => const SizedBox.square(
      dimension: 20,
      child: CircularProgressIndicator(strokeWidth: 2),
    ),
    PrintQueueStatus.completed => const Icon(Icons.check_circle_outline),
    PrintQueueStatus.failed => Icon(
      Icons.error_outline,
      color: Theme.of(context).colorScheme.error,
    ),
  };
}
