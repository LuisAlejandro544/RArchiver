/// Pantalla dedicada para comprimir archivos o carpetas con el motor Rust.
///
/// Permite elegir formato (ZIP, 7Z, TAR, TAR.GZ, TAR.BZ2, TAR.XZ, TAR.ZST),
/// nivel de compresión (0–9) y cifrado opcional AES-256.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:rarchiver/state/settings_provider.dart';
import 'package:rarchiver/state/tasks_provider.dart';
import 'package:rarchiver/widgets/crab_zipper_compress.dart';

class CompressScreen extends ConsumerStatefulWidget {
  const CompressScreen({super.key, required this.sourcePaths});

  final List<String> sourcePaths;

  @override
  ConsumerState<CompressScreen> createState() => _CompressScreenState();
}

class _CompressScreenState extends ConsumerState<CompressScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _passwordController;
  late rust.ArchiveFormat _format;
  late double _level;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _activeTaskId;
  String _activeFileName = '';

  @override
  void initState() {
    super.initState();
    final defaults = ref.read(settingsProvider);
    _format = defaults.defaultFormat == rust.ArchiveFormat.rar
        ? rust.ArchiveFormat.zip
        : defaults.defaultFormat;
    _level = defaults.defaultCompressionLevel.toDouble();
    final initialName = widget.sourcePaths.isNotEmpty
        ? p.basenameWithoutExtension(widget.sourcePaths.first)
        : 'respaldo_rarchiver';
    _nameController = TextEditingController(text: initialName);
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _supportsEncryption =>
      _format == rust.ArchiveFormat.zip || _format == rust.ArchiveFormat.sevenZ;

  Future<void> _submit() async {
    if (widget.sourcePaths.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay elementos seleccionados')),
      );
      return;
    }

    final rawName = _nameController.text.trim();
    if (rawName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe un nombre para el archivo')),
      );
      return;
    }

    final ext = formatExtension(_format);
    final fileName = rawName.endsWith(ext) ? rawName : '$rawName$ext';
    final parent = p.dirname(widget.sourcePaths.first);
    final outputPath = p.join(parent, fileName);

    final tasks = ref.read(tasksProvider.notifier);
    final taskId = tasks.startTask(
      title: 'Comprimir $fileName',
      subtitle: '${widget.sourcePaths.length} origen(es)',
    );
    setState(() {
      _submitting = true;
      _activeTaskId = taskId;
      _activeFileName = fileName;
    });

    try {
      final report = await RustService.compressEntries(
        rust.CompressRequest(
          sourcePaths: widget.sourcePaths,
          outputPath: outputPath,
          format: _format,
          compressionLevel: _level.round(),
          password: (_supportsEncryption && _passwordController.text.isNotEmpty)
              ? _passwordController.text
              : null,
          taskId: taskId,
        ),
      );
      tasks.completeTask(
        taskId,
        durationMs: report.durationMs.toInt(),
        subtitle: '${report.processedItems} archivo(s) → $outputPath',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Archivo creado: $fileName')),
      );
      Navigator.of(context).pop();
    } catch (err) {
      final cancelled = isCancelledError(err);
      if (cancelled) {
        tasks.markCancelled(taskId);
      } else {
        tasks.failTask(taskId, err.toString());
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cancelled ? 'Compresión cancelada' : 'Error al comprimir: $err',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
          _activeTaskId = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = formatExtension(_format);
    final activeTask = _activeTaskId == null
        ? null
        : ref
            .watch(tasksProvider)
            .where((t) => t.id == _activeTaskId)
            .firstOrNull;
    final progressFraction = activeTask?.progressFraction;
    String? statusLine;
    if (activeTask != null) {
      final parts = <String>[];
      if (progressFraction != null) {
        parts.add('${(progressFraction * 100).round()}%');
      }
      if (activeTask.bytesPerSecond > 0) {
        parts.add(formatTransferSpeed(activeTask.bytesPerSecond));
      }
      if (activeTask.currentItem.isNotEmpty) {
        parts.add(activeTask.currentItem);
      }
      if (parts.isNotEmpty) {
        statusLine = parts.join(' · ');
      }
    }

    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Crear archivo comprimido')),
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Elementos incluidos',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  for (final path in widget.sourcePaths.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded,
                              size: 16, color: AppPalette.tealAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              path,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (widget.sourcePaths.length > 5)
                    Text('... y ${widget.sourcePaths.length - 5} más'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: 'Nombre del archivo',
              suffixText: ext,
              prefixIcon: const Icon(Icons.drive_file_rename_outline_rounded),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<rust.ArchiveFormat>(
            initialValue: _format,
            decoration: const InputDecoration(
              labelText: 'Formato de compresión',
              prefixIcon: Icon(Icons.folder_zip_rounded),
            ),
            items: compressibleArchiveFormats
                .map(
                  (fmt) => DropdownMenuItem(
                    value: fmt,
                    child: Text(formatDisplayName(fmt)),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _format = value);
            },
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Nivel de compresión',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Chip(label: Text('${_level.round()} / 9')),
                    ],
                  ),
                  Slider(
                    value: _level,
                    min: 0,
                    max: 9,
                    divisions: 9,
                    activeColor: AppPalette.rustPrimary,
                    onChanged: (val) => setState(() => _level = val),
                  ),
                  Text(
                    _level.round() == 0
                        ? 'Solo almacenar (más rápido, sin reducir tamaño)'
                        : _level.round() <= 4
                            ? 'Equilibrio veloz ideal para baterías móviles'
                            : 'Compresión alta para ahorrar máximo espacio',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_supportsEncryption)
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: 'Contraseña AES-256 (opcional)',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Mostrar u ocultar contraseña',
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.rustPrimary,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.archive_rounded),
            label: Text(_submitting ? 'Comprimiendo en Rust...' : 'Crear $ext'),
              ),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !_submitting,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _submitting
                    ? CrabZipperCompressOverlay(
                        key: const ValueKey('compress-overlay'),
                        formatLabel: ext.replaceFirst('.', ''),
                        fileName: _activeFileName.isNotEmpty
                            ? _activeFileName
                            : '${_nameController.text.trim()}$ext',
                        progressFraction: progressFraction,
                        statusLine: statusLine,
                        isCancelling: activeTask?.isCancelling ?? false,
                        onCancel: _activeTaskId == null
                            ? null
                            : () => ref
                                .read(tasksProvider.notifier)
                                .cancelTask(_activeTaskId!),
                      )
                    : const SizedBox.shrink(key: ValueKey('compress-idle')),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  }
}
