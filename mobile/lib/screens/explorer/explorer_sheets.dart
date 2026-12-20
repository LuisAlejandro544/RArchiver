/// Hojas modales inferiores del explorador de archivos (ordenar y menú `+`).
///
/// Todas usan `useRootNavigator: true` para evitar conflictos de Overlay/Navigator
/// con `StatefulShellRoute`.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/text_viewer_screen.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:rarchiver/state/explorer_provider.dart';
import 'package:rarchiver/state/settings_provider.dart';
import 'package:rarchiver/widgets/confirm_dialogs.dart';

void showExplorerSortSheet({
  required BuildContext context,
  required AppSettingsState settings,
  required SettingsNotifier settingsNotifier,
  required ExplorerNotifier explorer,
}) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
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
              (rust.SortField.fileType, 'Extensión'),
            ])
              RadioListTile<rust.SortField>(
                value: option.$1,
                groupValue: settings.sortBy,
                activeColor: AppPalette.rustPrimary,
                title: Text(option.$2),
                onChanged: (value) {
                  if (value == null) return;
                  final asc = value == settings.sortBy ? !settings.ascending : true;
                  settingsNotifier.setSort(value, asc);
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
                await settingsNotifier.setShowHidden(val);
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

void showExplorerFabMenu({
  required BuildContext context,
  required String currentPath,
  required ExplorerNotifier explorer,
}) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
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
              subtitle: Text(
                currentPath,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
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
                backgroundColor: AppPalette.document,
                child: Icon(Icons.note_add_rounded, color: Colors.white),
              ),
              title: const Text('Nuevo archivo'),
              subtitle: const Text('Crea cualquier extensión (.txt, .json, .md, etc.)'),
              onTap: () async {
                Navigator.of(ctx).pop();
                final name = await showTextInputDialog(
                  context,
                  title: 'Crear archivo',
                  hintText: 'Ej: notas.txt, config.json, datos.bin',
                  confirmLabel: 'Crear',
                );
                if (name == null) return;
                final created = await explorer.createFile(name);
                if (!context.mounted || created == null) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Archivo creado: ${created.name}'),
                    action: SnackBarAction(
                      label: 'Abrir',
                      onPressed: () {
                        if (!context.mounted) return;
                        context.push(
                          '/text-viewer',
                          extra: TextViewerArgs(filePath: created.path),
                        );
                      },
                    ),
                  ),
                );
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
                context.push('/compress', extra: [currentPath]);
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
