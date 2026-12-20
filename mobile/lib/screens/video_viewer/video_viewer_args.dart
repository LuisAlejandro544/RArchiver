/// Argumentos de navegación para el visor nativo de video de RArchiver.
///
/// Permite abrir videos locales (con navegación entre hermanos) o extraer
/// temporalmente una pista de video desde un archivo comprimido.
library;

class VideoViewerArgs {
  const VideoViewerArgs({
    this.filePath,
    this.siblingPaths = const [],
    this.archivePath,
    this.archiveEntryPath,
    this.password,
    this.displayName,
  });

  final String? filePath;
  final List<String> siblingPaths;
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
