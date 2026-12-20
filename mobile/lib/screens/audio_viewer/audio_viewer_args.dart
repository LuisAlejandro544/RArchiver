/// Argumentos de navegación para el reproductor nativo de audio.
library;

class AudioViewerArgs {
  const AudioViewerArgs({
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
      archivePath != null && archiveEntryPath != null;
}
