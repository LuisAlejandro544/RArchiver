/// Capa de servicio que conecta Flutter con el núcleo nativo en Rust (`rarchiver_core`).
///
/// Los archivos dentro de `lib/src/rust/` son generados automáticamente por
/// `flutter_rust_bridge_codegen` v2.13.0 durante la compilación en GitHub Actions.
library;

import 'dart:typed_data';

import 'package:rarchiver/src/rust/api/bridge.dart' as bridge;
import 'package:rarchiver/src/rust/frb_generated.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class RustService {
  static bool _initialized = false;

  /// Inicializa la librería nativa `librarchiver_core.so` una sola vez.
  static Future<void> ensureInitialized() async {
    if (_initialized) return;
    await RustLib.init();
    _initialized = true;
  }

  /// Información del motor compilado (versión, arquitectura 32/64 bits y formatos).
  static rust.EngineInfo getEngineInfo() => bridge.getEngineInfo();

  static Future<List<rust.FileEntry>> listDirectory(
    String dirPath,
    rust.ListOptions options,
  ) {
    return bridge.apiListDirectory(dirPath: dirPath, options: options);
  }

  static Future<rust.FileEntry> createDirectory(
    String parentPath,
    String folderName,
  ) {
    return bridge.apiCreateDirectory(
      parentPath: parentPath,
      folderName: folderName,
    );
  }

  static Future<rust.FileEntry> createFile(
    String parentPath,
    String fileName,
  ) {
    return bridge.apiCreateFile(
      parentPath: parentPath,
      fileName: fileName,
    );
  }

  static Future<rust.FileEntry> renameEntry(String path, String newName) {
    return bridge.apiRenameEntry(path: path, newName: newName);
  }

  static Future<BigInt> deleteEntries(
    List<String> paths, {
    String? taskId,
  }) {
    return bridge.apiDeleteEntries(paths: paths, taskId: taskId);
  }

  static Future<BigInt> copyEntries(
    List<String> sources,
    String destDir, {
    bool overwrite = false,
    String? taskId,
  }) {
    return bridge.apiCopyEntries(
      sources: sources,
      destDir: destDir,
      overwrite: overwrite,
      taskId: taskId,
    );
  }

  static Future<BigInt> moveEntries(
    List<String> sources,
    String destDir, {
    bool overwrite = false,
    String? taskId,
  }) {
    return bridge.apiMoveEntries(
      sources: sources,
      destDir: destDir,
      overwrite: overwrite,
      taskId: taskId,
    );
  }

  static Future<List<rust.FileEntry>> searchEntries({
    required String rootPath,
    required String query,
    required bool includeHidden,
    int maxResults = 200,
  }) {
    return bridge.apiSearchEntries(
      rootPath: rootPath,
      query: query,
      includeHidden: includeHidden,
      maxResults: maxResults,
    );
  }

  static Future<rust.ArchiveSummary> inspectArchive(
    String archivePath, {
    String? password,
  }) {
    return bridge.apiInspectArchive(
      archivePath: archivePath,
      password: password,
    );
  }

  static Future<rust.OperationReport> extractArchive({
    required String archivePath,
    required String destDir,
    String? password,
    List<String>? selectedEntries,
    bool overwrite = false,
    String? taskId,
  }) {
    return bridge.apiExtractArchive(
      archivePath: archivePath,
      destDir: destDir,
      password: password,
      selectedEntries: selectedEntries,
      overwrite: overwrite,
      taskId: taskId,
    );
  }

  static Future<rust.OperationReport> compressEntries(
    rust.CompressRequest request,
  ) {
    return bridge.apiCompressEntries(request: request);
  }

  static Future<rust.FileHashReport> computeFileHashes(String filePath) {
    return bridge.apiComputeFileHashes(filePath: filePath);
  }

  static Future<rust.StorageAnalysis> analyzeStorage(
    String rootPath, {
    int topN = 15,
  }) {
    return bridge.apiAnalyzeStorage(rootPath: rootPath, topN: topN);
  }

  static Future<rust.TextFileChunk> readTextChunk({
    required String filePath,
    int offset = 0,
    int maxBytes = 128 * 1024,
  }) {
    return bridge.apiReadTextChunk(
      filePath: filePath,
      offset: BigInt.from(offset),
      maxBytes: maxBytes,
    );
  }

  static Future<List<rust.TextSearchHit>> searchTextInFile({
    required String filePath,
    required String query,
    int maxResults = 100,
  }) {
    return bridge.apiSearchTextInFile(
      filePath: filePath,
      query: query,
      maxResults: maxResults,
    );
  }

  static Future<rust.TextFileChunk> readArchiveTextPreview({
    required String archivePath,
    required String entryPath,
    String? password,
    int maxBytes = 256 * 1024,
  }) {
    return bridge.apiReadArchiveTextPreview(
      archivePath: archivePath,
      entryPath: entryPath,
      password: password,
      maxBytes: maxBytes,
    );
  }

  static Future<Uint8List> readArchiveBinaryPreview({
    required String archivePath,
    required String entryPath,
    String? password,
    int maxBytes = 12 * 1024 * 1024,
  }) {
    return bridge.apiReadArchiveBinaryPreview(
      archivePath: archivePath,
      entryPath: entryPath,
      password: password,
      maxBytes: maxBytes,
    );
  }

  static Future<rust.TextSaveReport> saveTextFile({
    required String filePath,
    required String content,
  }) {
    return bridge.apiSaveTextFile(filePath: filePath, content: content);
  }

  static Future<rust.RuntimeMetrics> getRuntimeMetrics() {
    return bridge.apiGetRuntimeMetrics();
  }

  static Future<rust.TaskProgress?> getTaskProgress(String taskId) {
    return bridge.apiGetTaskProgress(taskId: taskId);
  }

  static Future<bool> cancelTask(String taskId) {
    return bridge.apiCancelTask(taskId: taskId);
  }
}
