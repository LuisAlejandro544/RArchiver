/// Cola reactiva de tareas (compresión, extracción, copia, movimiento, hash).
///
/// Permite que el usuario supervise operaciones en segundo plano desde la
/// pestaña Tareas sin perder el progreso visual al navegar entre pantallas.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rarchiver/core/models/file_models.dart';

class TasksNotifier extends Notifier<List<FileTask>> {
  @override
  List<FileTask> build() => const [];

  String startTask({required String title, required String subtitle}) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final task = FileTask(
      id: id,
      title: title,
      subtitle: subtitle,
      status: TaskStatus.running,
      createdAt: DateTime.now(),
    );
    state = [task, ...state];
    return id;
  }

  void completeTask(String id, {int? durationMs, String? subtitle}) {
    state = [
      for (final item in state)
        if (item.id == id)
          item.copyWith(
            status: TaskStatus.completed,
            durationMs: durationMs,
            subtitle: subtitle,
          )
        else
          item,
    ];
  }

  void failTask(String id, String errorMessage) {
    state = [
      for (final item in state)
        if (item.id == id)
          item.copyWith(
            status: TaskStatus.failed,
            errorMessage: errorMessage,
          )
        else
          item,
    ];
  }

  void clearCompleted() {
    state = state.where((t) => t.status == TaskStatus.running).toList();
  }
}

final tasksProvider =
    NotifierProvider<TasksNotifier, List<FileTask>>(TasksNotifier.new);
