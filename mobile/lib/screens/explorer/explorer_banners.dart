/// Banners y vistas de estado del explorador de archivos.
///
/// Incluye:
/// - `ExplorerPermissionBanner`: solicitud de permiso completo de almacenamiento.
/// - `ExplorerSearchBanner`: resumen y limpieza de búsqueda activa.
/// - `ExplorerClipboardBanner`: acción de pegar archivos copiados/movidos.
/// - `ExplorerErrorView`: vista clara y diferenciada para carpetas con
///   **Acceso denegado**, **Carpeta corrupta o ilegible** o no encontradas.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

class ExplorerPermissionBanner extends StatelessWidget {
  const ExplorerPermissionBanner({super.key, required this.onGrant});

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

class ExplorerSearchBanner extends StatelessWidget {
  const ExplorerSearchBanner({
    super.key,
    required this.query,
    required this.onClear,
  });

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          Expanded(child: Text('Resultados para "$query"')),
          TextButton(onPressed: onClear, child: const Text('Limpiar')),
        ],
      ),
    );
  }
}

class ExplorerClipboardBanner extends StatelessWidget {
  const ExplorerClipboardBanner({
    super.key,
    required this.clipboard,
    required this.onCancel,
    required this.onPaste,
  });

  final ExplorerClipboard clipboard;
  final VoidCallback onCancel;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    final actionLabel = clipboard.mode == ClipboardMode.copy ? 'copiar' : 'mover';
    return Container(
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
              '${clipboard.paths.length} listo(s) para $actionLabel',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(onPressed: onCancel, child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.rustPrimary,
            ),
            onPressed: onPaste,
            child: const Text('Pegar aquí'),
          ),
        ],
      ),
    );
  }
}

/// Estado visual dedicado cuando una carpeta no se puede abrir por falta de
/// permisos (**Acceso denegado**) o por corrupción / error de lectura.
class ExplorerErrorView extends StatelessWidget {
  const ExplorerErrorView({
    super.key,
    required this.kind,
    required this.path,
    required this.onGoUp,
    required this.onRetry,
    this.rawMessage,
  });

  final DirectoryErrorKind kind;
  final String path;
  final VoidCallback onGoUp;
  final VoidCallback onRetry;
  final String? rawMessage;

  @override
  Widget build(BuildContext context) {
    final (icon, accentColor) = switch (kind) {
      DirectoryErrorKind.accessDenied => (Icons.lock_rounded, AppPalette.rustBright),
      DirectoryErrorKind.corrupted => (Icons.folder_off_rounded, Colors.redAccent),
      DirectoryErrorKind.notFound => (Icons.search_off_rounded, AppPalette.folder),
      DirectoryErrorKind.generic => (Icons.error_outline_rounded, Colors.redAccent),
    };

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
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(icon, size: 34, color: accentColor),
                ),
                const SizedBox(height: 14),
                Text(
                  directoryErrorTitle(kind),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  directoryErrorDescription(kind),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 10),
                Text(
                  path,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant
                            .withValues(alpha: 0.8),
                      ),
                ),
                if (kind == DirectoryErrorKind.generic &&
                    rawMessage != null &&
                    rawMessage!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    rawMessage!,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.redAccent),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onGoUp,
                        icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                        label: const Text('Subir'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppPalette.rustPrimary,
                        ),
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Reintentar'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
