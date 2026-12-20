/// Cola reactiva de tareas (compresión, extracción, copia, movimiento, borrado).
///
/// Consulta periódicamente el progreso real desde Rust (`getTaskProgress`)
/// para mostrar velocidad (KB/s, MB/s), porcentaje, bytes y archivo actual, y
/// permite abortar operaciones activas mediante cancelación cooperativa.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class TasksNotifier extends Notifier<List<FileTask>> {
  Timer? _pollTimer;
  bool _polling = false;

  @override
  List<FileTask> build() {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _pollTimer = null;
    });
    return const [];
  }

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
    _ensurePolling();
    return id;
  }

  void _ensurePolling() {
    if (_pollTimer != null) return;
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _pollRunningTasks(),
    );
  }

  void _stopPollingIfIdle() {
    if (!state.any((t) => t.status == TaskStatus.running)) {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  Future<void> _pollRunningTasks() async {
    if (_polling || !ref.mounted) return;
    final runningIds = state
        .where((t) => t.status == TaskStatus.running)
        .map((t) => t.id)
        .toList();
    if (runningIds.isEmpty) {
      _stopPollingIfIdle();
      return;
    }

    _polling = true;
    try {
      final updates = <String, rust.TaskProgress>{};
      for (final id in runningIds) {
        try {
          final snap = await RustService.getTaskProgress(id);
          if (snap != null) {
            updates[id] = snap;
          }
        } catch (_) {
          // Ignoramos errores puntuales de consulta si la tarea acaba de terminar.
        }
      }
      if (!ref.mounted || updates.isEmpty) return;
      state = [
        for (final item in state)
          if (item.status == TaskStatus.running && updates.containsKey(item.id))
            () {
              final snap = updates[item.id]!;
              return item.copyWith(
                processedBytes: snap.processedBytes.toInt(),
                totalBytes: snap.totalBytes.toInt(),
                processedItems: snap.processedItems.toInt(),
                totalItems: snap.totalItems.toInt(),
                bytesPerSecond: snap.bytesPerSecond.toInt(),
                elapsedMs: snap.elapsedMs.toInt(),
                currentItem: snap.currentItem,
                phase: snap.phase,
                isCancelling: item.isCancelling || snap.cancelled,
              );
            }()
          else
            item,
      ];
    } finally {
      _polling = false;
    }
  }

  Future<void> cancelTask(String id) async {
    state = [
      for (final item in state)
        if (item.id == id && item.status == TaskStatus.running)
          item.copyWith(isCancelling: true)
        else
          item,
    ];
    try {
      await RustService.cancelTask(id);
    } catch (_) {
      // Si la tarea ya concluyó en Rust, el estado se actualizará al terminar la llamada.
    }
  }

  void completeTask(String id, {int? durationMs, String? subtitle}) {
    state = [
      for (final item in state)
        if (item.id == id)
          item.copyWith(
            status: TaskStatus.completed,
            durationMs: durationMs,
            subtitle: subtitle,
            isCancelling: false,
            processedBytes:
                item.totalBytes > 0 ? item.totalBytes : item.processedBytes,
          )
        else
          item,
    ];
    _stopPollingIfIdle();
  }

  void markCancelled(String id, {int? durationMs}) {
    state = [
      for (final item in state)
        if (item.id == id)
          item.copyWith(
            status: TaskStatus.cancelled,
            durationMs: durationMs ?? item.elapsedMs,
            isCancelling: false,
          )
        else
          item,
    ];
    _stopPollingIfIdle();
  }

  void failTask(String id, String errorMessage) {
    if (isCancelledError(errorMessage)) {
      markCancelled(id);
      return;
    }
    state = [
      for (final item in state)
        if (item.id == id)
          item.copyWith(
            status: TaskStatus.failed,
            errorMessage: errorMessage,
            isCancelling: false,
          )
        else
          item,
    ];
    _stopPollingIfIdle();
  }

  void clearCompleted() {
    state = state.where((t) => t.status == TaskStatus.running).toList();
  }
}

final tasksProvider =
    NotifierProvider<TasksNotifier, List<FileTask>>(TasksNotifier.new);
