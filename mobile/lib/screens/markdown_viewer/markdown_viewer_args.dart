/// Argumentos de navegación para el visor nativo de Markdown (`.md`).
///
/// Soporta lectura directa desde disco o vista previa sin extraer desde un
/// archivo comprimido.
library;

class MarkdownViewerArgs {
  const MarkdownViewerArgs({
    this.filePath,
    this.archivePath,
    this.archiveEntryPath,
    this.password,
    this.displayName,
  });

  final String? filePath;
  final String? archivePath;
  final String? archiveEntryPath;
  final String? password;
  final String? displayName;

  bool get isArchivePreview =>
      archivePath != null &&
      archivePath!.isNotEmpty &&
      archiveEntryPath != null &&
      archiveEntryPath!.isNotEmpty;
}
