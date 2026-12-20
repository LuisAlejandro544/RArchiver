/// Estado del explorador multipestaña, selección múltiple y portapapeles.
///
/// Desacopla toda la coordinación de lectura/escritura hacia `RustService`
/// de las pantallas Flutter para mantener el código modular y fácil de depurar.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/services/storage_paths.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:rarchiver/state/settings_provider.dart';
import 'package:rarchiver/state/tasks_provider.dart';

enum PasteResult { success, conflict, error }

class ExplorerTab {
  const ExplorerTab({
    required this.id,
    required this.path,
  });

  final String id;
  final String path;

  String get label {
    if (path == StoragePaths.internalRoot) return 'Memoria';
    final base = p.basename(path);
    return base.isEmpty ? path : base;
  }

  ExplorerTab copyWith({String? path}) => ExplorerTab(id: id, path: path ?? this.path);
}

class ExplorerState {
  const ExplorerState({
    required this.tabs,
    this.activeTabIndex = 0,
    this.entries = const [],
    this.selectedPaths = const {},
    this.isLoading = false,
    this.errorMessage,
    this.errorKind,
    this.clipboard,
    this.searchQuery = '',
    this.isSearching = false,
  });

  final List<ExplorerTab> tabs;
  final int activeTabIndex;
  final List<rust.FileEntry> entries;
  final Set<String> selectedPaths;
  final bool isLoading;
  final String? errorMessage;
  final DirectoryErrorKind? errorKind;
  final ExplorerClipboard? clipboard;
  final String searchQuery;
  final bool isSearching;

  String get currentPath => tabs[activeTabIndex.clamp(0, tabs.length - 1)].path;
  bool get hasSelection => selectedPaths.isNotEmpty;

  ExplorerState copyWith({
    List<ExplorerTab>? tabs,
    int? activeTabIndex,
    List<rust.FileEntry>? entries,
    Set<String>? selectedPaths,
    bool? isLoading,
    String? errorMessage,
    DirectoryErrorKind? errorKind,
    bool clearError = false,
    ExplorerClipboard? clipboard,
    bool clearClipboard = false,
    String? searchQuery,
    bool? isSearching,
  }) {
    return ExplorerState(
      tabs: tabs ?? this.tabs,
      activeTabIndex: activeTabIndex ?? this.activeTabIndex,
      entries: entries ?? this.entries,
      selectedPaths: selectedPaths ?? this.selectedPaths,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorKind: clearError ? null : (errorKind ?? this.errorKind),
      clipboard: clearClipboard ? null : (clipboard ?? this.clipboard),
      searchQuery: searchQuery ?? this.searchQuery,
      isSearching: isSearching ?? this.isSearching,
    );
  }
}

class ExplorerNotifier extends Notifier<ExplorerState> {
  @override
  ExplorerState build() {
    final initial = StoragePaths.resolveInitialDirectory();
    return ExplorerState(
      tabs: [ExplorerTab(id: 'tab-1', path: initial)],
    );
  }

  Future<void> refresh() async {
    final target = state.currentPath;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final options = ref.read(settingsProvider).listOptions;
      final result = await RustService.listDirectory(target, options);
      if (!ref.mounted) return;
      state = state.copyWith(
        entries: result,
        isLoading: false,
        isSearching: false,
        searchQuery: '',
      );
    } catch (err) {
      if (!ref.mounted) return;
      final kind = classifyDirectoryError(err);
      state = state.copyWith(
        entries: const [],
        isLoading: false,
        errorMessage: err.toString(),
        errorKind: kind,
      );
    }
  }

  Future<void> navigateTo(String path) async {
    final updated = List<ExplorerTab>.from(state.tabs);
    updated[state.activeTabIndex] = updated[state.activeTabIndex].copyWith(path: path);
    state = state.copyWith(
      tabs: updated,
      selectedPaths: const {},
      searchQuery: '',
      isSearching: false,
    );
    await refresh();
  }

  Future<void> navigateUp() async {
    final parent = p.dirname(state.currentPath);
    if (parent != state.currentPath) {
      await navigateTo(parent);
    }
  }

  void openNewTab([String? path]) {
    final tabPath = path ?? StoragePaths.resolveInitialDirectory();
    final id = 'tab-${DateTime.now().millisecondsSinceEpoch}';
    final updated = [...state.tabs, ExplorerTab(id: id, path: tabPath)];
    state = state.copyWith(
      tabs: updated,
      activeTabIndex: updated.length - 1,
      selectedPaths: const {},
    );
    refresh();
  }

  void switchTab(int index) {
    if (index < 0 || index >= state.tabs.length) return;
    state = state.copyWith(activeTabIndex: index, selectedPaths: const {});
    refresh();
  }

  void closeTab(int index) {
    if (state.tabs.length <= 1) return;
    final updated = List<ExplorerTab>.from(state.tabs)..removeAt(index);
    final nextIndex = index >= updated.length ? updated.length - 1 : index;
    state = state.copyWith(
      tabs: updated,
      activeTabIndex: nextIndex,
      selectedPaths: const {},
    );
    refresh();
  }

  void toggleSelection(String path) {
    final next = Set<String>.from(state.selectedPaths);
    if (!next.add(path)) {
      next.remove(path);
    }
    state = state.copyWith(selectedPaths: next);
  }

  void selectAll() {
    state = state.copyWith(
      selectedPaths: state.entries.map((e) => e.path).toSet(),
    );
  }

  void clearSelection() {
    state = state.copyWith(selectedPaths: const {});
  }

  void copySelectionToClipboard(ClipboardMode mode) {
    if (state.selectedPaths.isEmpty) return;
    state = state.copyWith(
      clipboard: ExplorerClipboard(
        paths: state.selectedPaths.toList(),
        mode: mode,
      ),
      selectedPaths: const {},
    );
  }

  void clearClipboard() {
    state = state.copyWith(clearClipboard: true);
  }

  Future<PasteResult> pasteClipboard({bool overwrite = false}) async {
    final clip = state.clipboard;
    if (clip == null || clip.paths.isEmpty) return PasteResult.error;
    final tasks = ref.read(tasksProvider.notifier);
    final label = clip.mode == ClipboardMode.copy ? 'Copiar' : 'Mover';
    final taskId = tasks.startTask(
      title: '$label ${clip.paths.length} elemento(s)',
      subtitle: 'Destino: ${state.currentPath}',
    );
    final sw = Stopwatch()..start();
    try {
      if (clip.mode == ClipboardMode.copy) {
        await RustService.copyEntries(
          clip.paths,
          state.currentPath,
          overwrite: overwrite,
          taskId: taskId,
        );
      } else {
        await RustService.moveEntries(
          clip.paths,
          state.currentPath,
          overwrite: overwrite,
          taskId: taskId,
        );
        if (!ref.mounted) return PasteResult.success;
        state = state.copyWith(clearClipboard: true);
      }
      sw.stop();
      tasks.completeTask(taskId, durationMs: sw.elapsedMilliseconds);
      if (!ref.mounted) return PasteResult.success;
      await refresh();
      return PasteResult.success;
    } catch (err) {
      if (isCancelledError(err)) {
        tasks.markCancelled(taskId, durationMs: sw.elapsedMilliseconds);
        if (!ref.mounted) return PasteResult.error;
        await refresh();
        return PasteResult.error;
      }
      tasks.failTask(taskId, err.toString());
      if (!ref.mounted) return PasteResult.error;
      if (isAlreadyExistsError(err)) {
        state = state.copyWith(errorMessage: err.toString());
        return PasteResult.conflict;
      }
      state = state.copyWith(errorMessage: err.toString());
      return PasteResult.error;
    }
  }

  /// Crea una carpeta y navega inmediatamente a su interior.
  Future<void> createFolder(String name) async {
    try {
      final created = await RustService.createDirectory(state.currentPath, name);
      if (!ref.mounted) return;
      await navigateTo(created.path);
    } catch (err) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: err.toString());
    }
  }

  /// Crea un archivo vacío (cualquier extensión) y actualiza el listado actual.
  Future<rust.FileEntry?> createFile(String name) async {
    try {
      final created = await RustService.createFile(state.currentPath, name);
      if (!ref.mounted) return created;
      await refresh();
      return created;
    } catch (err) {
      if (!ref.mounted) return null;
      state = state.copyWith(errorMessage: err.toString());
      return null;
    }
  }

  Future<void> rename(String path, String newName) async {
    try {
      await RustService.renameEntry(path, newName);
      if (!ref.mounted) return;
      await refresh();
    } catch (err) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: err.toString());
    }
  }

  Future<void> deletePaths(List<String> paths) async {
    final tasks = ref.read(tasksProvider.notifier);
    final taskId = tasks.startTask(
      title: 'Eliminar ${paths.length} elemento(s)',
      subtitle: state.currentPath,
    );
    final sw = Stopwatch()..start();
    try {
      await RustService.deleteEntries(paths, taskId: taskId);
      sw.stop();
      tasks.completeTask(taskId, durationMs: sw.elapsedMilliseconds);
      if (!ref.mounted) return;
      state = state.copyWith(selectedPaths: const {});
      await refresh();
    } catch (err) {
      if (isCancelledError(err)) {
        tasks.markCancelled(taskId, durationMs: sw.elapsedMilliseconds);
        if (!ref.mounted) return;
        await refresh();
        return;
      }
      tasks.failTask(taskId, err.toString());
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: err.toString());
    }
  }

  Future<void> search(String query) async {
    if (query.trim().isEmpty) {
      await refresh();
      return;
    }
    state = state.copyWith(
      isLoading: true,
      isSearching: true,
      searchQuery: query.trim(),
      clearError: true,
    );
    try {
      final includeHidden = ref.read(settingsProvider).showHidden;
      final hits = await RustService.searchEntries(
        rootPath: state.currentPath,
        query: query.trim(),
        includeHidden: includeHidden,
      );
      if (!ref.mounted) return;
      state = state.copyWith(entries: hits, isLoading: false);
    } catch (err) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: err.toString(),
        errorKind: classifyDirectoryError(err),
      );
    }
  }
}

final explorerProvider =
    NotifierProvider<ExplorerNotifier, ExplorerState>(ExplorerNotifier.new);
