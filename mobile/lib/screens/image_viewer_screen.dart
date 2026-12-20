/// Visor nativo de imágenes de RArchiver con zoom táctil, rotación y vista previa
/// directa dentro de archivos comprimidos (ZIP, 7Z y TAR) sin extraer a disco.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:share_plus/share_plus.dart';

/// Argumentos de navegación para el visor nativo de imágenes.
class ImageViewerArgs {
  const ImageViewerArgs({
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

class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({super.key, required this.args});

  final ImageViewerArgs args;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  static const int _maxCacheWidth = 2048;

  late final TransformationController _transformController;
  late List<String> _playlist;
  int _currentIndex = 0;

  Uint8List? _archiveBytes;
  bool _loading = false;
  String? _error;
  bool _showChrome = true;
  int _quarterTurns = 0;
  int? _fileSizeBytes;
  Size? _imageDimensions;

  ImageStream? _infoStream;
  ImageStreamListener? _infoListener;

  bool get _isArchive => widget.args.isArchivePreview;

  String? get _activeFilePath {
    if (_isArchive) return null;
    if (_playlist.isNotEmpty) return _playlist[_currentIndex];
    return widget.args.filePath;
  }

  String get _title {
    if (_isArchive) {
      return widget.args.displayName ??
          p.basename(widget.args.archiveEntryPath!);
    }
    final path = _activeFilePath;
    return path == null ? 'Imagen' : p.basename(path);
  }

  @override
  void initState() {
    super.initState();
    _transformController = TransformationController();

    final initial = widget.args.filePath;
    if (!_isArchive && widget.args.siblingPaths.isNotEmpty && initial != null) {
      _playlist = List<String>.from(widget.args.siblingPaths);
      final idx = _playlist.indexOf(initial);
      _currentIndex = idx >= 0 ? idx : 0;
    } else if (initial != null) {
      _playlist = [initial];
      _currentIndex = 0;
    } else {
      _playlist = const [];
    }

    Future.microtask(_loadCurrent);
  }

  @override
  void dispose() {
    _detachInfoListener();
    _transformController.dispose();
    super.dispose();
  }

  void _detachInfoListener() {
    if (_infoStream != null && _infoListener != null) {
      _infoStream!.removeListener(_infoListener!);
    }
    _infoStream = null;
    _infoListener = null;
  }

  Future<void> _loadCurrent() async {
    _detachInfoListener();
    _transformController.value = Matrix4.identity();
    setState(() {
      _loading = true;
      _error = null;
      _quarterTurns = 0;
      _imageDimensions = null;
      _fileSizeBytes = null;
    });

    try {
      if (_isArchive) {
        final bytes = await RustService.readArchiveBinaryPreview(
          archivePath: widget.args.archivePath!,
          entryPath: widget.args.archiveEntryPath!,
          password: widget.args.password,
        );
        if (!mounted) return;
        setState(() {
          _archiveBytes = bytes;
          _fileSizeBytes = bytes.length;
          _loading = false;
        });
        _resolveDimensions(MemoryImage(bytes));
      } else {
        final path = _activeFilePath;
        if (path == null || path.isEmpty) {
          setState(() {
            _error = 'Ruta de imagen no válida.';
            _loading = false;
          });
          return;
        }
        final file = File(path);
        if (!await file.exists()) {
          if (!mounted) return;
          setState(() {
            _error = 'El archivo de imagen no existe.';
            _loading = false;
          });
          return;
        }
        final len = await file.length();
        if (!mounted) return;
        setState(() {
          _fileSizeBytes = len;
          _loading = false;
        });
        _resolveDimensions(FileImage(file));
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString();
        _loading = false;
      });
    }
  }

  void _resolveDimensions(ImageProvider provider) {
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        if (!mounted) return;
        setState(() {
          _imageDimensions = Size(
            info.image.width.toDouble(),
            info.image.height.toDouble(),
          );
        });
        _detachInfoListener();
      },
      onError: (_, _) => _detachInfoListener(),
    );
    _infoStream = stream;
    _infoListener = listener;
    stream.addListener(listener);
  }

  void _toggleZoom() {
    final currentScale = _transformController.value.getMaxScaleOnAxis();
    if (currentScale > 1.2) {
      _transformController.value = Matrix4.identity();
    } else {
      _transformController.value = Matrix4.diagonal3Values(2.5, 2.5, 1.0);
    }
  }

  void _navigateSibling(int delta) {
    if (_playlist.length <= 1) return;
    final next = (_currentIndex + delta).clamp(0, _playlist.length - 1);
    if (next == _currentIndex) return;
    setState(() => _currentIndex = next);
    _loadCurrent();
  }

  void _showInfoSheet() {
    final source = _isArchive
        ? '${widget.args.archivePath} → ${widget.args.archiveEntryPath}'
        : (_activeFilePath ?? '—');
    final dims = _imageDimensions == null
        ? 'Desconocida'
        : '${_imageDimensions!.width.round()} × ${_imageDimensions!.height.round()} px';
    final sizeLabel = _fileSizeBytes == null ? '—' : formatBytes(_fileSizeBytes!);
    final ext = p.extension(_title).replaceFirst('.', '').toUpperCase();

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.image_rounded, color: AppPalette.image),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
              _InfoRow('Formato', ext.isEmpty ? 'Imagen' : ext),
              _InfoRow('Resolución', dims),
              _InfoRow('Tamaño', sizeLabel),
              _InfoRow('Ubicación', source),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasSiblings = !_isArchive && _playlist.length > 1;
    final canPrev = hasSiblings && _currentIndex > 0;
    final canNext = hasSiblings && _currentIndex < _playlist.length - 1;

    return Scaffold(
      backgroundColor: const Color(0xFF06080C),
      extendBodyBehindAppBar: true,
      appBar: _showChrome
          ? AppBar(
              backgroundColor: const Color(0xCC0A0C10),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16),
                  ),
                  if (hasSiblings)
                    Text(
                      '${_currentIndex + 1} de ${_playlist.length}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppPalette.rustBright,
                      ),
                    )
                  else if (_isArchive)
                    const Text(
                      'Vista previa dentro de archivo comprimido',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppPalette.tealAccent,
                      ),
                    ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Rotar 90°',
                  onPressed: () =>
                      setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
                  icon: const Icon(Icons.rotate_right_rounded),
                ),
                IconButton(
                  tooltip: 'Información',
                  onPressed: _showInfoSheet,
                  icon: const Icon(Icons.info_outline_rounded),
                ),
                if (!_isArchive && _activeFilePath != null) ...[
                  IconButton(
                    tooltip: 'Verificar hashes',
                    onPressed: () => context.push('/hash', extra: _activeFilePath),
                    icon: const Icon(Icons.fingerprint_rounded),
                  ),
                  IconButton(
                    tooltip: 'Compartir',
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(files: [XFile(_activeFilePath!)]),
                    ),
                    icon: const Icon(Icons.share_rounded),
                  ),
                ],
              ],
            )
          : null,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppPalette.rustPrimary),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.broken_image_rounded,
                          size: 56,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppPalette.rustPrimary,
                          ),
                          onPressed: _loadCurrent,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                )
              : GestureDetector(
                  onTap: () => setState(() => _showChrome = !_showChrome),
                  onDoubleTap: _toggleZoom,
                  child: Center(
                    child: InteractiveViewer(
                      transformationController: _transformController,
                      minScale: 0.5,
                      maxScale: 6.0,
                      boundaryMargin: const EdgeInsets.all(80),
                      child: RotatedBox(
                        quarterTurns: _quarterTurns,
                        child: _isArchive
                            ? Image.memory(
                                _archiveBytes!,
                                cacheWidth: _maxCacheWidth,
                                fit: BoxFit.contain,
                                errorBuilder: (_, err, _) => _ImageErrorBox(
                                  message: 'No se pudo decodificar la imagen: $err',
                                ),
                              )
                            : Image.file(
                                File(_activeFilePath!),
                                cacheWidth: _maxCacheWidth,
                                fit: BoxFit.contain,
                                errorBuilder: (_, err, _) => _ImageErrorBox(
                                  message: 'No se pudo decodificar la imagen: $err',
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
      bottomNavigationBar: _showChrome && (hasSiblings || _imageDimensions != null)
          ? Container(
              color: const Color(0xCC0A0C10),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      if (hasSiblings)
                        IconButton.filledTonal(
                          tooltip: 'Imagen anterior',
                          onPressed: canPrev ? () => _navigateSibling(-1) : null,
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                      Expanded(
                        child: Text(
                          [
                            if (_imageDimensions != null)
                              '${_imageDimensions!.width.round()}×${_imageDimensions!.height.round()}',
                            if (_fileSizeBytes != null) formatBytes(_fileSizeBytes!),
                          ].join(' · '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (hasSiblings)
                        IconButton.filledTonal(
                          tooltip: 'Siguiente imagen',
                          onPressed: canNext ? () => _navigateSibling(1) : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                    ],
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _ImageErrorBox extends StatelessWidget {
  const _ImageErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.broken_image_outlined, size: 48, color: Colors.white54),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium,
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
