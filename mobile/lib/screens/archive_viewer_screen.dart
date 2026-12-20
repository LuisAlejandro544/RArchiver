/// Pantalla dedicada para inspeccionar y extraer archivos comprimidos.
///
/// Muestra metadatos reales del archivo (entradas, relación de compresión,
/// cifrado), permite seleccionar archivos puntuales y solicitar contraseña
/// cuando el contenedor está protegido con AES-256.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/audio_viewer_screen.dart';
import 'package:rarchiver/screens/image_viewer_screen.dart';
import 'package:rarchiver/screens/markdown_viewer_screen.dart';
import 'package:rarchiver/screens/text_viewer_screen.dart';
import 'package:rarchiver/screens/video_viewer_screen.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:rarchiver/state/tasks_provider.dart';
import 'package:rarchiver/widgets/confirm_dialogs.dart';

class ArchiveViewerScreen extends ConsumerStatefulWidget {
  const ArchiveViewerScreen({super.key, required this.archivePath});

  final String archivePath;

  @override
  ConsumerState<ArchiveViewerScreen> createState() => _ArchiveViewerScreenState();
}

class _ArchiveViewerScreenState extends ConsumerState<ArchiveViewerScreen> {
  rust.ArchiveSummary? _summary;
  bool _loading = true;
  String? _error;
  String? _password;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await RustService.inspectArchive(
        widget.archivePath,
        password: _password,
      );
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString();
        _loading = false;
      });
    }
  }

  Future<void> _extract({required bool onlySelected, bool overwrite = false}) async {
    final summary = _summary;
    if (summary == null) return;

    String? pwd = _password;
    if (summary.isEncrypted && (pwd == null || pwd.isEmpty)) {
      pwd = await showTextInputDialog(
        context,
        title: 'Archivo protegido',
        hintText: 'Introduce la contraseña',
        confirmLabel: 'Extraer',
        obscureText: true,
      );
      if (pwd == null) return;
      _password = pwd;
    }

    final folderName = archiveBaseName(widget.archivePath);
    final destDir = p.join(p.dirname(widget.archivePath), folderName);

    final tasks = ref.read(tasksProvider.notifier);
    final taskId = tasks.startTask(
      title: 'Extraer ${p.basename(widget.archivePath)}',
      subtitle: 'Destino: $destDir',
    );

    try {
      final report = await RustService.extractArchive(
        archivePath: widget.archivePath,
        destDir: destDir,
        password: pwd,
        selectedEntries: onlySelected ? _selected.toList() : null,
        overwrite: overwrite,
        taskId: taskId,
      );
      tasks.completeTask(
        taskId,
        durationMs: report.durationMs.toInt(),
        subtitle: '${report.processedItems} elemento(s) extraídos en $destDir',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Extraídos ${report.processedItems} elemento(s) en $destDir'),
        ),
      );
    } catch (err) {
      if (isCancelledError(err)) {
        tasks.markCancelled(taskId);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Extracción cancelada')),
        );
        return;
      }
      tasks.failTask(taskId, err.toString());
      if (!mounted) return;
      if (!overwrite && isAlreadyExistsError(err)) {
        final confirm = await showOverwriteConfirmDialog(
          context,
          title: 'Archivo existente',
          message:
              'Ya existe uno o más archivos en "$destDir". ¿Deseas sobrescribirlos?',
        );
        if (confirm && mounted) {
          await _extract(onlySelected: onlySelected, overwrite: true);
        }
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al extraer: $err')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final ratio = (summary != null && summary.totalUncompressedBytes.toInt() > 0)
        ? (1 - (summary.archiveSizeBytes.toInt() / summary.totalUncompressedBytes.toInt())) * 100
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          p.basename(widget.archivePath),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Introducir contraseña',
            onPressed: () async {
              final pwd = await showTextInputDialog(
                context,
                title: 'Contraseña del archivo',
                hintText: 'Clave AES-256 / 7Z',
                confirmLabel: 'Aplicar',
                obscureText: true,
              );
              if (pwd != null) {
                _password = pwd;
                await _load();
              }
            },
            icon: const Icon(Icons.key_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        if (_error!.toLowerCase().contains('contraseña') ||
                            _error!.toLowerCase().contains('password')) ...[
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppPalette.rustPrimary,
                            ),
                            onPressed: () async {
                              final pwd = await showTextInputDialog(
                                context,
                                title: 'Contraseña del archivo',
                                hintText: 'Clave AES-256 / 7Z',
                                confirmLabel: 'Abrir',
                                obscureText: true,
                              );
                              if (pwd != null) {
                                _password = pwd;
                                await _load();
                              }
                            },
                            icon: const Icon(Icons.key_rounded),
                            label: const Text('Introducir contraseña'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Card(
                      margin: const EdgeInsets.all(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: AppPalette.rustPrimary.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.folder_zip_rounded,
                                color: AppPalette.rustBright,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${formatItemCount(summary!.totalEntries.toInt())} · ${ratio.clamp(0, 99).toStringAsFixed(1)}% ahorro',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Comprimido: ${formatBytes(summary.archiveSizeBytes.toInt())} · Original: ${formatBytes(summary.totalUncompressedBytes.toInt())}',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                  if (summary.isEncrypted)
                                    const Padding(
                                      padding: EdgeInsets.only(top: 4),
                                      child: Text(
                                        'Protegido con contraseña',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppPalette.rustBright,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: summary.entries.length,
                        itemBuilder: (context, idx) {
                          final item = summary.entries[idx];
                          final checked = _selected.contains(item.path);
                          final canPreviewMarkdown = !item.isDir && isMarkdownFileName(item.name);
                          final canPreviewText = !item.isDir && isTextFileName(item.name);
                          final canPreviewImage = !item.isDir && isImageFileName(item.name);
                          final canPreviewAudio = !item.isDir && isAudioFileName(item.name);
                          final canPreviewVideo = !item.isDir && isVideoFileName(item.name);
                          final canPreviewAny = canPreviewMarkdown ||
                              canPreviewText ||
                              canPreviewImage ||
                              canPreviewAudio ||
                              canPreviewVideo;

                          void openPreview() {
                            if (canPreviewImage) {
                              context.push(
                                '/image-viewer',
                                extra: ImageViewerArgs(
                                  archivePath: widget.archivePath,
                                  archiveEntryPath: item.path,
                                  password: _password,
                                  displayName: item.name,
                                ),
                              );
                            } else if (canPreviewAudio) {
                              context.push(
                                '/audio-viewer',
                                extra: AudioViewerArgs(
                                  archivePath: widget.archivePath,
                                  archiveEntryPath: item.path,
                                  password: _password,
                                  displayName: item.name,
                                ),
                              );
                            } else if (canPreviewVideo) {
                              context.push(
                                '/video-viewer',
                                extra: VideoViewerArgs(
                                  archivePath: widget.archivePath,
                                  archiveEntryPath: item.path,
                                  password: _password,
                                  displayName: item.name,
                                ),
                              );
                            } else if (canPreviewMarkdown) {
                              context.push(
                                '/markdown-viewer',
                                extra: MarkdownViewerArgs(
                                  archivePath: widget.archivePath,
                                  archiveEntryPath: item.path,
                                  password: _password,
                                  displayName: item.name,
                                ),
                              );
                            } else if (canPreviewText) {
                              context.push(
                                '/text-viewer',
                                extra: TextViewerArgs(
                                  archivePath: widget.archivePath,
                                  archiveEntryPath: item.path,
                                  password: _password,
                                  displayName: item.name,
                                ),
                              );
                            }
                          }

                          return ListTile(
                            dense: true,
                            leading: Checkbox(
                              value: checked,
                              activeColor: AppPalette.rustPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              onChanged: (_) {
                                setState(() {
                                  if (!checked) {
                                    _selected.add(item.path);
                                  } else {
                                    _selected.remove(item.path);
                                  }
                                });
                              },
                            ),
                            title: Text(
                              item.path,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            subtitle: Text(
                              item.isDir
                                  ? 'Carpeta'
                                  : '${formatBytes(item.uncompressedSize.toInt())} → ${formatBytes(item.compressedSize.toInt())}',
                            ),
                            trailing: canPreviewAny
                                ? IconButton(
                                    tooltip: canPreviewImage
                                        ? 'Previsualizar imagen'
                                        : canPreviewAudio
                                            ? 'Reproducir audio'
                                            : canPreviewVideo
                                                ? 'Reproducir video'
                                                : canPreviewMarkdown
                                                    ? 'Ver Markdown'
                                                    : 'Previsualizar texto',
                                    icon: Icon(
                                      canPreviewImage
                                          ? Icons.image_outlined
                                          : canPreviewAudio
                                              ? Icons.audiotrack_rounded
                                              : canPreviewVideo
                                                  ? Icons.movie_outlined
                                                  : canPreviewMarkdown
                                                      ? Icons.article_rounded
                                                      : Icons.visibility_outlined,
                                      size: 20,
                                      color: canPreviewImage
                                          ? AppPalette.image
                                          : canPreviewAudio
                                              ? AppPalette.audio
                                              : canPreviewVideo
                                                  ? AppPalette.video
                                                  : canPreviewMarkdown
                                                      ? AppPalette.document
                                                      : AppPalette.code,
                                    ),
                                    onPressed: openPreview,
                                  )
                                : Icon(
                                    item.isDir
                                        ? Icons.folder_rounded
                                        : Icons.insert_drive_file_rounded,
                                    size: 18,
                                    color: item.isDir
                                        ? AppPalette.folder
                                        : AppPalette.other,
                                  ),
                            onTap: () {
                              if (canPreviewAny) {
                                openPreview();
                              } else {
                                setState(() {
                                  if (!checked) {
                                    _selected.add(item.path);
                                  } else {
                                    _selected.remove(item.path);
                                  }
                                });
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
      bottomNavigationBar: summary == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    if (_selected.isNotEmpty) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _extract(onlySelected: true),
                          icon: const Icon(Icons.checklist_rounded),
                          label: Text('Extraer (${_selected.length})'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppPalette.rustPrimary,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => _extract(onlySelected: false),
                        icon: const Icon(Icons.unarchive_rounded),
                        label: const Text('Extraer todo'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
