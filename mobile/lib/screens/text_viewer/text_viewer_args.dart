/// Parámetros de navegación hacia el visor y editor nativo de texto.
library;

import 'package:path/path.dart' as p;

class TextViewerArgs {
  const TextViewerArgs({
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
      archivePath != null && archiveEntryPath != null;

  String get title {
    if (displayName != null && displayName!.isNotEmpty) return displayName!;
    if (archiveEntryPath != null && archiveEntryPath!.isNotEmpty) {
      return p.basename(archiveEntryPath!);
    }
    if (filePath != null && filePath!.isNotEmpty) {
      return p.basename(filePath!);
    }
    return 'Visor de texto';
  }
}
