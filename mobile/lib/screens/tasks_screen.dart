/// Pantalla de historial y cola de tareas ejecutadas en el motor Rust.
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
                final (color, icon, statusText) = switch (task.status) {
                  TaskStatus.running => (AppPalette.rustBright, Icons.sync_rounded, 'En curso...'),
                  TaskStatus.completed => (
                      AppPalette.apk,
                      Icons.check_circle_rounded,
                      task.durationMs != null ? 'Completado en ${task.durationMs} ms' : 'Completado',
                    ),
                  TaskStatus.failed => (
                      Colors.redAccent,
                      Icons.error_rounded,
                      task.errorMessage ?? 'Error',
                    ),
                };

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(icon, color: color),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                task.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          task.subtitle,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        if (task.status == TaskStatus.running)
                          const LinearProgressIndicator(
                            color: AppPalette.rustPrimary,
                          )
                        else
                          Text(
                            statusText,
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
