/// Reproductor nativo de video de RArchiver usando `video_player` (BSD-3-Clause).
///
/// Soporta reproducción local fluida con navegación entre videos hermanos,
/// velocidad variable, bucle, pantalla completa horizontal y vista previa desde
/// archivos comprimidos mediante extracción temporal autolimpiable en `dispose()`.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/video_viewer/video_controls_overlay.dart';
import 'package:rarchiver/screens/video_viewer/video_viewer_args.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

export 'package:rarchiver/screens/video_viewer/video_viewer_args.dart';

class VideoViewerScreen extends StatefulWidget {
  const VideoViewerScreen({super.key, required this.args});

  final VideoViewerArgs args;

  @override
  State<VideoViewerScreen> createState() => _VideoViewerScreenState();
}

class _VideoViewerScreenState extends State<VideoViewerScreen> {
  static const List<double> _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  VideoPlayerController? _controller;
  Timer? _hideControlsTimer;

  late List<String> _playlist;
  int _currentIndex = 0;

  Directory? _tempPreviewDir;
  int? _fileSizeBytes;
  bool _loading = true;
  String? _error;

  bool _showControls = true;
  bool _isMuted = false;
  bool _isLooping = false;
  bool _isFullscreen = false;
  double _playbackSpeed = 1.0;

  bool get _isArchive => widget.args.isArchivePreview;

  String? get _activeFilePath {
    if (_isArchive) return null;
    if (_playlist.isNotEmpty) return _playlist[_currentIndex];
    return widget.args.filePath;
  }

  String get _title {
    if (_isArchive) {
      return widget.args.displayName ?? p.basename(widget.args.archiveEntryPath!);
    }
    final path = _activeFilePath;
    return path == null ? 'Video' : p.basename(path);
  }

  @override
  void initState() {
    super.initState();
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

    Future.microtask(_loadAndPlay);
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    _disposeController();
    _cleanupTempPreview();
    if (_isFullscreen) {
      _restoreSystemUi();
    }
    super.dispose();
  }

  void _disposeController() {
    final ctrl = _controller;
    if (ctrl != null) {
      ctrl.removeListener(_onControllerTick);
      ctrl.dispose();
      _controller = null;
    }
  }

  void _onControllerTick() {
    if (!mounted) return;
    setState(() {});
  }

  void _cleanupTempPreview() {
    final dir = _tempPreviewDir;
    if (dir != null) {
      dir.delete(recursive: true).catchError((_) => dir);
    }
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    if (_controller?.value.isPlaying == true) {
      _hideControlsTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && _controller?.value.isPlaying == true) {
          setState(() => _showControls = false);
        }
      });
    }
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _scheduleHideControls();
    } else {
      _hideControlsTimer?.cancel();
    }
  }

  Future<String> _extractArchiveVideo() async {
    final tempRoot = await getTemporaryDirectory();
    final previewRoot = Directory(p.join(tempRoot.path, 'rarchiver_video_preview'));
    if (await previewRoot.exists()) {
      await previewRoot.delete(recursive: true);
    }
    final runDir = Directory(
      p.join(previewRoot.path, '${DateTime.now().millisecondsSinceEpoch}'),
    );
    await runDir.create(recursive: true);
    _tempPreviewDir = previewRoot;

    final entryPath = widget.args.archiveEntryPath!;
    await RustService.extractArchive(
      archivePath: widget.args.archivePath!,
      destDir: runDir.path,
      password: widget.args.password,
      selectedEntries: [entryPath],
      overwrite: true,
    );

    final normalizedRel = entryPath.replaceAll('\\', '/');
    final direct = File(p.join(runDir.path, normalizedRel));
    if (await direct.exists()) return direct.path;

    final baseName = p.basename(normalizedRel);
    await for (final entity in runDir.list(recursive: true, followLinks: false)) {
      if (entity is File && p.basename(entity.path) == baseName) {
        return entity.path;
      }
    }
    throw Exception('No se encontró el archivo de video extraído.');
  }

  Future<void> _loadAndPlay() async {
    _hideControlsTimer?.cancel();
    setState(() {
      _loading = true;
      _error = null;
      _showControls = true;
    });

    try {
      _disposeController();

      final String targetPath;
      if (_isArchive) {
        targetPath = await _extractArchiveVideo();
      } else {
        final local = _activeFilePath;
        if (local == null || local.isEmpty) {
          throw Exception('Ruta de video no válida.');
        }
        if (!await File(local).exists()) {
          throw Exception('El archivo de video no existe.');
        }
        targetPath = local;
      }

      final size = await File(targetPath).length();
      final ctrl = VideoPlayerController.file(File(targetPath));
      await ctrl.initialize();
      await ctrl.setLooping(_isLooping);
      await ctrl.setVolume(_isMuted ? 0.0 : 1.0);
      await ctrl.setPlaybackSpeed(_playbackSpeed);
      ctrl.addListener(_onControllerTick);
      await ctrl.play();

      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _controller = ctrl;
        _fileSizeBytes = size;
        _loading = false;
      });
      _scheduleHideControls();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString();
        _loading = false;
      });
    }
  }

  Future<void> _togglePlay() async {
    final ctrl = _controller;
    if (ctrl == null) return;
    if (ctrl.value.isPlaying) {
      await ctrl.pause();
      _hideControlsTimer?.cancel();
    } else {
      if (ctrl.value.position >= ctrl.value.duration &&
          ctrl.value.duration > Duration.zero) {
        await ctrl.seekTo(Duration.zero);
      }
      await ctrl.play();
      _scheduleHideControls();
    }
  }

  Future<void> _seekBy(Duration delta) async {
    final ctrl = _controller;
    if (ctrl == null) return;
    final total = ctrl.value.duration.inMilliseconds;
    final target = (ctrl.value.position + delta).inMilliseconds.clamp(0, total);
    await ctrl.seekTo(Duration(milliseconds: target));
    _scheduleHideControls();
  }

  Future<void> _toggleMute() async {
    final next = !_isMuted;
    setState(() => _isMuted = next);
    await _controller?.setVolume(next ? 0.0 : 1.0);
    _scheduleHideControls();
  }

  Future<void> _toggleLoop() async {
    final next = !_isLooping;
    setState(() => _isLooping = next);
    await _controller?.setLooping(next);
    _scheduleHideControls();
  }

  Future<void> _selectSpeed(double speed) async {
    setState(() => _playbackSpeed = speed);
    await _controller?.setPlaybackSpeed(speed);
    _scheduleHideControls();
  }

  void _navigateVideo(int delta) {
    if (_playlist.length <= 1) return;
    final next = (_currentIndex + delta).clamp(0, _playlist.length - 1);
    if (next == _currentIndex) return;
    setState(() => _currentIndex = next);
    _loadAndPlay();
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    if (next) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await _restoreSystemUi();
    }
    _scheduleHideControls();
  }

  Future<void> _restoreSystemUi() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(const []);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final hasSiblings = !_isArchive && _playlist.length > 1;
    final canPrev = hasSiblings && _currentIndex > 0;
    final canNext = hasSiblings && _currentIndex < _playlist.length - 1;

    final subtitleParts = <String>[
      if (hasSiblings) '${_currentIndex + 1}/${_playlist.length}',
      if (_fileSizeBytes != null) formatBytes(_fileSizeBytes!),
      if (ctrl != null && ctrl.value.size.width > 0)
        '${ctrl.value.size.width.round()}×${ctrl.value.size.height.round()}',
      if (_isArchive) 'Temporal desde comprimido',
    ];

    return PopScope(
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullscreen) {
          _toggleFullscreen();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _loading
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppPalette.rustPrimary),
                    SizedBox(height: 14),
                    Text(
                      'Preparando reproductor de video...',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videocam_off_rounded,
                            size: 56,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text('Volver'),
                              ),
                              const SizedBox(width: 10),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppPalette.rustPrimary,
                                ),
                                onPressed: _loadAndPlay,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Reintentar'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _toggleControls,
                        onDoubleTap: _togglePlay,
                        child: Center(
                          child: ctrl != null
                              ? AspectRatio(
                                  aspectRatio: ctrl.value.aspectRatio > 0
                                      ? ctrl.value.aspectRatio
                                      : 16 / 9,
                                  child: VideoPlayer(ctrl),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                      if (ctrl != null)
                        VideoControlsOverlay(
                          visible: _showControls,
                          title: _title,
                          subtitle: subtitleParts.join(' · '),
                          isPlaying: ctrl.value.isPlaying,
                          isMuted: _isMuted,
                          isLooping: _isLooping,
                          isFullscreen: _isFullscreen,
                          playbackSpeed: _playbackSpeed,
                          speeds: _speeds,
                          position: ctrl.value.position,
                          duration: ctrl.value.duration,
                          isArchive: _isArchive,
                          canPrev: canPrev,
                          canNext: canNext,
                          onBack: () {
                            if (_isFullscreen) {
                              _toggleFullscreen();
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                          onTogglePlay: _togglePlay,
                          onSeekBy: _seekBy,
                          onSeekTo: (pos) {
                            ctrl.seekTo(pos);
                            _scheduleHideControls();
                          },
                          onPrev: () => _navigateVideo(-1),
                          onNext: () => _navigateVideo(1),
                          onToggleMute: _toggleMute,
                          onToggleLoop: _toggleLoop,
                          onSelectSpeed: _selectSpeed,
                          onToggleFullscreen: _toggleFullscreen,
                          onHash: _activeFilePath != null
                              ? () => context.push('/hash', extra: _activeFilePath)
                              : null,
                          onShare: _activeFilePath != null
                              ? () => SharePlus.instance.share(
                                    ShareParams(files: [XFile(_activeFilePath!)]),
                                  )
                              : null,
                        ),
                    ],
                  ),
      ),
    );
  }
}
