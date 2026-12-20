/// Pantalla de historial y cola de tareas ejecutadas en el motor Rust.
///
/// Muestra progreso real (porcentaje, bytes procesados/totales, velocidad en
/// KB/s o MB/s, ETA, archivo actual) y un botón **Abortar** en tareas activas.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/state/tasks_provider.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);
    final notifier = ref.read(tasksProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cola de tareas'),
        actions: [
          if (tasks.isNotEmpty)
            IconButton(
              tooltip: 'Limpiar historial',
              onPressed: notifier.clearCompleted,
              icon: const Icon(Icons.cleaning_services_rounded),
            ),
        ],
      ),
      body: tasks.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.task_alt_rounded,
                    size: 62,
                    color: Theme.of(context).dividerColor,
                  ),
                  const SizedBox(height: 10),
                  const Text('Sin tareas registradas por ahora'),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: tasks.length,
              itemBuilder: (context, idx) {
                final task = tasks[idx];
                return _TaskCard(
                  task: task,
                  onAbort: () => notifier.cancelTask(task.id),
                );
              },
            ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.onAbort,
  });

  final FileTask task;
  final VoidCallback onAbort;

  @override
  Widget build(BuildContext context) {
    final isRunning = task.status == TaskStatus.running;
    final (color, icon, statusText) = switch (task.status) {
      TaskStatus.running => (
          task.isCancelling ? Colors.amber : AppPalette.rustBright,
          Icons.sync_rounded,
          task.isCancelling ? 'Cancelando...' : 'En curso...',
        ),
      TaskStatus.completed => (
          AppPalette.apk,
          Icons.check_circle_rounded,
          task.durationMs != null
              ? 'Completado en ${formatDuration(Duration(milliseconds: task.durationMs!))} (${task.durationMs} ms)'
              : 'Completado',
        ),
      TaskStatus.cancelled => (
          Colors.amber,
          Icons.cancel_rounded,
          'Operación cancelada por el usuario',
        ),
      TaskStatus.failed => (
          Colors.redAccent,
          Icons.error_rounded,
          task.errorMessage ?? 'Error',
        ),
    };

    final fraction = task.progressFraction;
    final percentLabel =
        fraction != null ? '${(fraction * 100).round()}%' : null;
    final remainingBytes =
        task.totalBytes > task.processedBytes ? task.totalBytes - task.processedBytes : 0;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                if (isRunning && percentLabel != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppPalette.rustPrimary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      percentLabel,
                      style: const TextStyle(
                        color: AppPalette.rustBright,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              task.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (isRunning) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 7,
                  color: task.isCancelling ? Colors.amber : AppPalette.rustPrimary,
                  backgroundColor: AppPalette.rustPrimary.withValues(alpha: 0.16),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _MetricBadge(
                    icon: Icons.speed_rounded,
                    label: formatTransferSpeed(task.bytesPerSecond),
                    color: AppPalette.rustBright,
                  ),
                  if (task.totalBytes > 0)
                    _MetricBadge(
                      icon: Icons.storage_rounded,
                      label:
                          '${formatBytes(task.processedBytes)} / ${formatBytes(task.totalBytes)}',
                    )
                  else if (task.processedBytes > 0)
                    _MetricBadge(
                      icon: Icons.storage_rounded,
                      label: formatBytes(task.processedBytes),
                    ),
                  if (task.totalItems > 0)
                    _MetricBadge(
                      icon: Icons.insert_drive_file_outlined,
                      label: '${task.processedItems} / ${task.totalItems} arch.',
                    ),
                  if (remainingBytes > 0 && task.bytesPerSecond > 0)
                    _MetricBadge(
                      icon: Icons.schedule_rounded,
                      label: 'ETA ${formatEta(remainingBytes, task.bytesPerSecond)}',
                      color: AppPalette.tealAccent,
                    ),
                ],
              ),
              if (task.currentItem.isNotEmpty || task.phase.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  [
                    if (task.phase.isNotEmpty) task.phase,
                    if (task.currentItem.isNotEmpty) task.currentItem,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                      ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      task.elapsedMs > 0
                          ? 'Tiempo: ${formatDuration(Duration(milliseconds: task.elapsedMs))}'
                          : statusText,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          task.isCancelling ? Colors.amber : Colors.redAccent,
                      side: BorderSide(
                        color: (task.isCancelling ? Colors.amber : Colors.redAccent)
                            .withValues(alpha: 0.6),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: task.isCancelling ? null : onAbort,
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: Text(task.isCancelling ? 'Abortando...' : 'Abortar'),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                statusText,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricBadge extends StatelessWidget {
  const _MetricBadge({
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effective = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: effective),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: effective,
          ),
        ),
      ],
    );
  }
}
