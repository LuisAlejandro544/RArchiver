/// Pantalla principal del explorador de archivos multipestaña de RArchiver.
///
/// Coordina permisos Android 11+, navegación entre pestañas y el contenido de
/// la carpeta actual delegando la barra de pestañas, banners, estados de error
/// (**Acceso denegado** / **Carpeta corrupta o ilegible**) y hojas modales a
/// los submódulos en `screens/explorer/`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/permission_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/audio_viewer_screen.dart';
import 'package:rarchiver/screens/explorer/explorer_banners.dart';
import 'package:rarchiver/screens/explorer/explorer_sheets.dart';
import 'package:rarchiver/screens/explorer/explorer_tabs_bar.dart';
import 'package:rarchiver/screens/image_viewer_screen.dart';
import 'package:rarchiver/screens/markdown_viewer_screen.dart';
import 'package:rarchiver/screens/text_viewer_screen.dart';
import 'package:rarchiver/screens/video_viewer_screen.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:rarchiver/state/explorer_provider.dart';
import 'package:rarchiver/state/settings_provider.dart';
import 'package:rarchiver/widgets/breadcrumb_bar.dart';
import 'package:rarchiver/widgets/confirm_dialogs.dart';
import 'package:rarchiver/widgets/file_tile.dart';
import 'package:rarchiver/widgets/quick_action_sheet.dart';
import 'package:share_plus/share_plus.dart';

class ExplorerScreen extends ConsumerStatefulWidget {
  const ExplorerScreen({super.key});

  @override
  ConsumerState<ExplorerScreen> createState() => _ExplorerScreenState();
}

class _ExplorerScreenState extends ConsumerState<ExplorerScreen>
    with WidgetsBindingObserver {
  bool _hasPermission = true;
  bool _checkingPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_bootstrap);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _recheckPermission();
    }
  }

  Future<void> _bootstrap() async {
    final granted = await PermissionService.hasStoragePermission();
    if (!mounted) return;
    setState(() => _hasPermission = granted);
    if (granted) {
      await ref.read(explorerProvider.notifier).refresh();
    }
  }

  Future<void> _recheckPermission() async {
    if (_checkingPermission) return;
    _checkingPermission = true;
    try {
      final granted = await PermissionService.hasStoragePermission();
      if (!mounted) return;
      final wasGranted = _hasPermission;
      if (granted != _hasPermission) {
        setState(() => _hasPermission = granted);
      }
      if (granted && !wasGranted) {
        await ref.read(explorerProvider.notifier).refresh();
      }
    } finally {
      _checkingPermission = false;
    }
  }

  Future<void> _requestPermission() async {
    final granted = await PermissionService.requestStoragePermission();
    if (!mounted) return;
    setState(() => _hasPermission = granted);
    if (granted) {
      await ref.read(explorerProvider.notifier).refresh();
    } else {
      await PermissionService.openSystemSettings();
    }
  }

  void _openImageViewer(rust.FileEntry entry) {
    final siblings = ref
        .read(explorerProvider)
        .entries
        .where((e) => !e.isDir && isImageFileName(e.name))
        .map((e) => e.path)
        .toList();
    context.push(
      '/image-viewer',
      extra: ImageViewerArgs(filePath: entry.path, siblingPaths: siblings),
    );
  }

  void _openAudioViewer(rust.FileEntry entry) {
    final siblings = ref
        .read(explorerProvider)
        .entries
        .where((e) => !e.isDir && isAudioFileName(e.name))
        .map((e) => e.path)
        .toList();
    context.push(
      '/audio-viewer',
      extra: AudioViewerArgs(filePath: entry.path, siblingPaths: siblings),
    );
  }

  void _openVideoViewer(rust.FileEntry entry) {
    final siblings = ref
        .read(explorerProvider)
        .entries
        .where((e) => !e.isDir && isVideoFileName(e.name))
        .map((e) => e.path)
        .toList();
    context.push(
      '/video-viewer',
      extra: VideoViewerArgs(filePath: entry.path, siblingPaths: siblings),
    );
  }

  void _openMarkdownViewer(rust.FileEntry entry) {
    context.push(
      '/markdown-viewer',
      extra: MarkdownViewerArgs(filePath: entry.path),
    );
  }

  void _openEntry(rust.FileEntry entry) {
    final explorer = ref.read(explorerProvider.notifier);
    if (entry.isDir) {
      explorer.navigateTo(entry.path);
    } else if (isApkFileName(entry.name)) {
      context.push('/apk-inspector', extra: entry.path);
    } else if (isArchiveFileName(entry.name)) {
      context.push('/archive', extra: entry.path);
    } else if (isImageFileName(entry.name)) {
      _openImageViewer(entry);
    } else if (isAudioFileName(entry.name)) {
      _openAudioViewer(entry);
    } else if (isVideoFileName(entry.name)) {
      _openVideoViewer(entry);
    } else if (isMarkdownFileName(entry.name)) {
      _openMarkdownViewer(entry);
    } else if (isTextFileName(entry.name)) {
      context.push('/text-viewer', extra: TextViewerArgs(filePath: entry.path));
    } else {
      OpenFilex.open(entry.path);
    }
  }

  void _showEntrySheet(rust.FileEntry entry) {
    final explorer = ref.read(explorerProvider.notifier);
    final settings = ref.read(settingsProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => QuickActionSheet(
        entry: entry,
        isBookmarked: settings.bookmarks.contains(entry.path),
        onOpen: () => _openEntry(entry),
        onViewAsText: () => context.push(
          '/text-viewer',
          extra: TextViewerArgs(filePath: entry.path),
        ),
        onViewImage: () => _openImageViewer(entry),
        onPlayAudio: () => _openAudioViewer(entry),
        onPlayVideo: () => _openVideoViewer(entry),
        onViewMarkdown: () => _openMarkdownViewer(entry),
        onInspectApk: () => context.push('/apk-inspector', extra: entry.path),
        onInspectArchive: () => context.push('/archive', extra: entry.path),
        onCompress: () => context.push('/compress', extra: [entry.path]),
        onHash: () => context.push('/hash', extra: entry.path),
        onCopy: () {
          explorer.toggleSelection(entry.path);
          explorer.copySelectionToClipboard(ClipboardMode.copy);
        },
        onMove: () {
          explorer.toggleSelection(entry.path);
          explorer.copySelectionToClipboard(ClipboardMode.move);
        },
        onRename: () async {
          final name = await showTextInputDialog(
            context,
            title: 'Renombrar',
            hintText: 'Nuevo nombre',
            initialValue: entry.name,
            confirmLabel: 'Renombrar',
          );
          if (name != null) await explorer.rename(entry.path, name);
        },
        onShare: () => SharePlus.instance.share(
          ShareParams(files: [XFile(entry.path)]),
        ),
        onBookmark: () => settingsNotifier.toggleBookmark(entry.path),
        onProperties: () => showFilePropertiesDialog(context, entry),
        onDelete: () async {
          final confirm = await showDeleteConfirmDialog(context, itemCount: 1);
          if (confirm) await explorer.deletePaths([entry.path]);
        },
      ),
    );
  }

  Future<void> _handlePaste() async {
    final explorer = ref.read(explorerProvider.notifier);
    final result = await explorer.pasteClipboard(overwrite: false);
    if (!mounted || result != PasteResult.conflict) return;

    final confirm = await showOverwriteConfirmDialog(
      context,
      title: 'Archivo existente',
      message:
          'Ya existe un archivo o carpeta con el mismo nombre en esta ubicación. ¿Deseas sobrescribirlo?',
    );
    if (confirm && mounted) {
      await explorer.pasteClipboard(overwrite: true);
    }
  }

  Widget _buildContentBody(
    BuildContext context,
    ExplorerState state,
    ExplorerNotifier explorer,
    AppSettingsState settings,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.entries.isEmpty && state.errorMessage != null) {
      return ExplorerErrorView(
        kind: state.errorKind ?? classifyDirectoryError(state.errorMessage!),
        path: state.currentPath,
        rawMessage: state.errorMessage,
        onGoUp: explorer.navigateUp,
        onRetry: explorer.refresh,
      );
    }

    if (state.entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.folder_open_rounded,
              size: 62,
              color: Theme.of(context).dividerColor,
            ),
            const SizedBox(height: 10),
            const Text('Esta carpeta está vacía'),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: explorer.refresh,
      child: settings.viewMode == ViewMode.list
          ? ListView.builder(
              padding: const EdgeInsets.only(bottom: 92),
              itemCount: state.entries.length,
              itemBuilder: (context, idx) {
                final entry = state.entries[idx];
                return FileListTile(
                  entry: entry,
                  selected: state.selectedPaths.contains(entry.path),
                  selectionMode: state.hasSelection,
                  onTap: () => state.hasSelection
                      ? explorer.toggleSelection(entry.path)
                      : _openEntry(entry),
                  onLongPress: () => explorer.toggleSelection(entry.path),
                  onMorePressed: () => _showEntrySheet(entry),
                );
              },
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 92),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.05,
              ),
              itemCount: state.entries.length,
              itemBuilder: (context, idx) {
                final entry = state.entries[idx];
                return FileGridCard(
                  entry: entry,
                  selected: state.selectedPaths.contains(entry.path),
                  onTap: () => state.hasSelection
                      ? explorer.toggleSelection(entry.path)
                      : _openEntry(entry),
                  onLongPress: () => explorer.toggleSelection(entry.path),
                  onMorePressed: () => _showEntrySheet(entry),
                );
              },
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(explorerProvider);
    final explorer = ref.read(explorerProvider.notifier);
    final settings = ref.watch(settingsProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: state.hasSelection
            ? Text('${state.selectedPaths.length} seleccionado(s)')
            : Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppPalette.rustPrimary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.folder_zip_rounded,
                      color: AppPalette.rustBright,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text('RArchiver'),
                ],
              ),
        leading: state.hasSelection
            ? IconButton(
                tooltip: 'Cancelar selección',
                onPressed: explorer.clearSelection,
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        actions: state.hasSelection
            ? [
                IconButton(
                  tooltip: 'Seleccionar todo',
                  onPressed: explorer.selectAll,
                  icon: const Icon(Icons.select_all_rounded),
                ),
                IconButton(
                  tooltip: 'Comprimir selección',
                  onPressed: () {
                    final paths = state.selectedPaths.toList();
                    explorer.clearSelection();
                    context.push('/compress', extra: paths);
                  },
                  icon: const Icon(Icons.archive_rounded),
                ),
                IconButton(
                  tooltip: 'Copiar',
                  onPressed: () =>
                      explorer.copySelectionToClipboard(ClipboardMode.copy),
                  icon: const Icon(Icons.copy_rounded),
                ),
                IconButton(
                  tooltip: 'Mover',
                  onPressed: () =>
                      explorer.copySelectionToClipboard(ClipboardMode.move),
                  icon: const Icon(Icons.drive_file_move_rounded),
                ),
                IconButton(
                  tooltip: 'Eliminar',
                  onPressed: () async {
                    final ok = await showDeleteConfirmDialog(
                      context,
                      itemCount: state.selectedPaths.length,
                    );
                    if (ok) {
                      await explorer.deletePaths(state.selectedPaths.toList());
                    }
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ]
            : [
                IconButton(
                  tooltip: 'Buscar',
                  onPressed: () async {
                    final query = await showTextInputDialog(
                      context,
                      title: 'Buscar archivos',
                      hintText: 'Ej: .apk, respaldo, foto',
                      initialValue: state.searchQuery,
                      confirmLabel: 'Buscar',
                    );
                    if (query != null) await explorer.search(query);
                  },
                  icon: const Icon(Icons.search_rounded),
                ),
                IconButton(
                  tooltip: 'Vista lista/cuadrícula',
                  onPressed: settingsNotifier.toggleViewMode,
                  icon: Icon(
                    settings.viewMode == ViewMode.list
                        ? Icons.grid_view_rounded
                        : Icons.view_list_rounded,
                  ),
                ),
                IconButton(
                  tooltip: 'Ordenar',
                  onPressed: () => showExplorerSortSheet(
                    context: context,
                    settings: settings,
                    settingsNotifier: settingsNotifier,
                    explorer: explorer,
                  ),
                  icon: const Icon(Icons.sort_rounded),
                ),
                IconButton(
                  tooltip: 'Ajustes',
                  onPressed: () => context.push('/settings'),
                  icon: const Icon(Icons.settings_rounded),
                ),
              ],
      ),
      body: !_hasPermission
          ? ExplorerPermissionBanner(onGrant: _requestPermission)
          : Column(
              children: [
                ExplorerTabsBar(
                  tabs: state.tabs,
                  activeTabIndex: state.activeTabIndex,
                  onSelectTab: explorer.switchTab,
                  onCloseTab: explorer.closeTab,
                  onNewTab: explorer.openNewTab,
                ),
                const SizedBox(height: 2),
                BreadcrumbBar(
                  currentPath: state.currentPath,
                  onSegmentTap: explorer.navigateTo,
                ),
                const SizedBox(height: 4),
                const Divider(height: 1),
                if (state.isSearching)
                  ExplorerSearchBanner(
                    query: state.searchQuery,
                    onClear: explorer.refresh,
                  ),
                if (state.clipboard != null)
                  ExplorerClipboardBanner(
                    clipboard: state.clipboard!,
                    onCancel: explorer.clearClipboard,
                    onPaste: _handlePaste,
                  ),
                // Si hay elementos visibles pero ocurrió un error en otra acción (ej. renombrar/pegar)
                if (state.errorMessage != null && state.entries.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                Expanded(
                  child: _buildContentBody(context, state, explorer, settings),
                ),
              ],
            ),
      floatingActionButton: _hasPermission
          ? FloatingActionButton(
              tooltip: 'Nueva acción',
              onPressed: () => showExplorerFabMenu(
                context: context,
                currentPath: state.currentPath,
                explorer: explorer,
              ),
              child: const Icon(Icons.add_rounded, size: 26),
            )
          : null,
    );
  }
}
