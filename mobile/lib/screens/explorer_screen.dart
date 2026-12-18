/// Pantalla principal del explorador de archivos multipestaña de RArchiver.
///
/// Integra gestión de permisos Android 11+, pestañas independientes,
/// barra de ruta táctil, búsqueda recursiva, ordenamiento, selección múltiple,
/// portapapeles de copiar/mover y acceso directo a compresión y hashes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/permission_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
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

class _ExplorerScreenState extends ConsumerState<ExplorerScreen> {
  bool _hasPermission = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_bootstrap);
  }

  Future<void> _bootstrap() async {
    final granted = await PermissionService.hasStoragePermission();
    if (!mounted) return;
    setState(() => _hasPermission = granted);
    if (granted) {
      await ref.read(explorerProvider.notifier).refresh();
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

  void _openEntry(rust.FileEntry entry) {
    final explorer = ref.read(explorerProvider.notifier);
    if (entry.isDir) {
      explorer.navigateTo(entry.path);
    } else if (isArchiveFileName(entry.name)) {
      context.push('/archive', extra: entry.path);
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
      isScrollControlled: true,
      builder: (_) => QuickActionSheet(
        entry: entry,
        isBookmarked: settings.bookmarks.contains(entry.path),
        onOpen: () => _openEntry(entry),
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

  void _showSortDialog() {
    final settings = ref.read(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final explorer = ref.read(explorerProvider.notifier);

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ordenar y visualizar',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              for (final option in const [
                (rust.SortField.name, 'Nombre'),
                (rust.SortField.size, 'Tamaño'),
                (rust.SortField.modified, 'Fecha de modificación'),
                (rust.SortField.extension, 'Extensión'),
              ])
                RadioListTile<rust.SortField>(
                  value: option.$1,
                  groupValue: settings.sortBy,
                  activeColor: AppPalette.rustPrimary,
                  title: Text(option.$2),
                  onChanged: (value) {
                    if (value == null) return;
                    final asc = value == settings.sortBy ? !settings.ascending : true;
                    notifier.setSort(value, asc);
                    explorer.refresh();
                    Navigator.of(ctx).pop();
                  },
                ),
              const Divider(),
              SwitchListTile(
                value: settings.showHidden,
                activeThumbColor: AppPalette.rustPrimary,
                title: const Text('Mostrar archivos ocultos (.)'),
                onChanged: (val) async {
                  await notifier.setShowHidden(val);
                  await explorer.refresh();
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFabMenu() {
    final explorer = ref.read(explorerProvider.notifier);
    final current = ref.read(explorerProvider).currentPath;

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppPalette.folder,
                  child: Icon(Icons.create_new_folder_rounded, color: Colors.white),
                ),
                title: const Text('Nueva carpeta'),
                subtitle: Text(current, maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final name = await showTextInputDialog(
                    context,
                    title: 'Crear carpeta',
                    hintText: 'Nombre de la carpeta',
                    confirmLabel: 'Crear',
                  );
                  if (name != null) await explorer.createFolder(name);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppPalette.rustPrimary,
                  child: Icon(Icons.archive_rounded, color: Colors.white),
                ),
                title: const Text('Comprimir carpeta actual'),
                subtitle: const Text('ZIP, 7Z, TAR, GZ, BZ2, XZ o ZST'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  context.push('/compress', extra: [current]);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppPalette.tealAccent,
                  child: Icon(Icons.tab_rounded, color: Colors.white),
                ),
                title: const Text('Abrir nueva pestaña'),
                subtitle: const Text('Explorar otra ruta en paralelo'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  explorer.openNewTab();
                },
              ),
            ],
          ),
        ),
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
            : const Row(
                children: [
                  Icon(Icons.folder_zip_rounded, color: AppPalette.rustBright),
                  SizedBox(width: 8),
                  Text(
                    'RArchiver',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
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
                  onPressed: () => explorer.copySelectionToClipboard(ClipboardMode.copy),
                  icon: const Icon(Icons.copy_rounded),
                ),
                IconButton(
                  tooltip: 'Mover',
                  onPressed: () => explorer.copySelectionToClipboard(ClipboardMode.move),
                  icon: const Icon(Icons.drive_file_move_rounded),
                ),
                IconButton(
                  tooltip: 'Eliminar',
                  onPressed: () async {
                    final ok = await showDeleteConfirmDialog(
                      context,
                      itemCount: state.selectedPaths.length,
                    );
                    if (ok) await explorer.deletePaths(state.selectedPaths.toList());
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
                  onPressed: _showSortDialog,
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
          ? _PermissionBanner(onGrant: _requestPermission)
          : Column(
              children: [
                // Barra de pestañas multipropósito
                SizedBox(
                  height: 44,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    itemCount: state.tabs.length + 1,
                    itemBuilder: (context, idx) {
                      if (idx == state.tabs.length) {
                        return IconButton(
                          tooltip: 'Nueva pestaña',
                          onPressed: explorer.openNewTab,
                          icon: const Icon(Icons.add_rounded, size: 20),
                        );
                      }
                      final tab = state.tabs[idx];
                      final active = idx == state.activeTabIndex;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InputChip(
                          selected: active,
                          selectedColor: AppPalette.rustPrimary.withValues(alpha: 0.25),
                          label: Text(tab.label),
                          onPressed: () => explorer.switchTab(idx),
                          onDeleted: state.tabs.length > 1
                              ? () => explorer.closeTab(idx)
                              : null,
                        ),
                      );
                    },
                  ),
                ),
                BreadcrumbBar(
                  currentPath: state.currentPath,
                  onSegmentTap: explorer.navigateTo,
                ),
                if (state.isSearching)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppPalette.tealAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('Resultados para "${state.searchQuery}"'),
                        ),
                        TextButton(
                          onPressed: explorer.refresh,
                          child: const Text('Limpiar'),
                        ),
                      ],
                    ),
                  ),
                if (state.clipboard != null)
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppPalette.rustPrimary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppPalette.rustBright.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.assignment_rounded, color: AppPalette.rustBright),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${state.clipboard!.paths.length} listo(s) para ${state.clipboard!.mode == ClipboardMode.copy ? "copiar" : "mover"}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton(
                          onPressed: explorer.clearClipboard,
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppPalette.rustPrimary,
                          ),
                          onPressed: explorer.pasteClipboard,
                          child: const Text('Pegar aquí'),
                        ),
                      ],
                    ),
                  ),
                if (state.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                Expanded(
                  child: state.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : state.entries.isEmpty
                          ? Center(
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
                            )
                          : RefreshIndicator(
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
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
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
                            ),
                ),
              ],
            ),
      floatingActionButton: _hasPermission
          ? FloatingActionButton.extended(
              onPressed: _showFabMenu,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Acción'),
            )
          : null,
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onGrant});

  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppPalette.rustPrimary.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.folder_shared_rounded,
                    size: 36,
                    color: AppPalette.rustBright,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Acceso a todos los archivos',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'RArchiver necesita permiso completo de almacenamiento para explorar carpetas, comprimir respaldos y extraer archivos desde tu teléfono.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.rustPrimary,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: onGrant,
                  icon: const Icon(Icons.verified_user_rounded),
                  label: const Text('Conceder permiso'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
