/// Reproductor nativo de audio de RArchiver usando `audioplayers` (MIT).
///
/// Gestiona la reproducción local y la extracción temporal autolimpiable
/// desde comprimidos, delegando la interfaz a `screens/audio_viewer/`.
library;

import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/audio_viewer/audio_artwork_card.dart';
import 'package:rarchiver/screens/audio_viewer/audio_controls_card.dart';
import 'package:rarchiver/screens/audio_viewer/audio_origin_card.dart';
import 'package:rarchiver/screens/audio_viewer/audio_viewer_args.dart';
import 'package:share_plus/share_plus.dart';

export 'package:rarchiver/screens/audio_viewer/audio_viewer_args.dart';

class AudioViewerScreen extends StatefulWidget {
  const AudioViewerScreen({super.key, required this.args});

  final AudioViewerArgs args;

  @override
  State<AudioViewerScreen> createState() => _AudioViewerScreenState();
}

class _AudioViewerScreenState extends State<AudioViewerScreen> {
  static const List<double> _speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

  late final AudioPlayer _player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  late List<String> _playlist;
  int _currentIndex = 0;

  String? _resolvedPath;
  Directory? _tempPreviewDir;
  int? _fileSizeBytes;

  bool _loading = true;
  String? _error;
  bool _isPlaying = false;
  bool _loop = false;
  double _playbackRate = 1.0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _draggingSlider = false;
  double _dragValueMs = 0;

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
    return path == null ? 'Audio' : p.basename(path);
  }

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _bindPlayerStreams();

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

  void _bindPlayerStreams() {
    _subscriptions.add(
      _player.onPlayerStateChanged.listen((state) {
        if (!mounted) return;
        setState(() => _isPlaying = state == PlayerState.playing);
      }),
    );
    _subscriptions.add(
      _player.onDurationChanged.listen((dur) {
        if (!mounted) return;
        setState(() => _duration = dur);
      }),
    );
    _subscriptions.add(
      _player.onPositionChanged.listen((pos) {
        if (!mounted || _draggingSlider) return;
        setState(() => _position = pos);
      }),
    );
    _subscriptions.add(
      _player.onPlayerComplete.listen((_) {
        if (!mounted) return;
        if (!_loop &&
            _playlist.length > 1 &&
            _currentIndex < _playlist.length - 1) {
          _navigateTrack(1);
        } else if (!_loop) {
          setState(() {
            _isPlaying = false;
            _position = _duration;
          });
        }
      }),
    );
  }

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _player.dispose();
    _cleanupTempPreview();
    super.dispose();
  }

  void _cleanupTempPreview() {
    final dir = _tempPreviewDir;
    if (dir != null) {
      dir.delete(recursive: true).catchError((_) => dir);
    }
  }

  Future<String> _extractArchiveTrack() async {
    final tempRoot = await getTemporaryDirectory();
    final previewRoot =
        Directory(p.join(tempRoot.path, 'rarchiver_audio_preview'));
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

    // Respaldo seguro buscando el archivo extraído dentro de la carpeta temporal.
    final baseName = p.basename(normalizedRel);
    await for (final entity in runDir.list(recursive: true, followLinks: false)) {
      if (entity is File && p.basename(entity.path) == baseName) {
        return entity.path;
      }
    }
    throw Exception('No se encontró la pista de audio extraída.');
  }

  Future<void> _loadAndPlay() async {
    setState(() {
      _loading = true;
      _error = null;
      _position = Duration.zero;
      _duration = Duration.zero;
    });

    try {
      await _player.stop();
      final String targetPath;
      if (_isArchive) {
        targetPath = await _extractArchiveTrack();
      } else {
        final local = _activeFilePath;
        if (local == null || local.isEmpty) {
          throw Exception('Ruta de audio no válida.');
        }
        final file = File(local);
        if (!await file.exists()) {
          throw Exception('El archivo de audio no existe.');
        }
        targetPath = local;
      }

      final size = await File(targetPath).length();
      await _player.setReleaseMode(_loop ? ReleaseMode.loop : ReleaseMode.stop);
      await _player.play(DeviceFileSource(targetPath));
      if (_playbackRate != 1.0) {
        await _player.setPlaybackRate(_playbackRate);
      }

      if (!mounted) return;
      setState(() {
        _resolvedPath = targetPath;
        _fileSizeBytes = size;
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

  Future<void> _togglePlayPause() async {
    if (_resolvedPath == null) return;
    if (_isPlaying) {
      await _player.pause();
    } else if (_duration > Duration.zero && _position >= _duration) {
      await _player.seek(Duration.zero);
      await _player.resume();
    } else {
      await _player.resume();
    }
  }

  Future<void> _seekBy(Duration delta) async {
    if (_duration <= Duration.zero) return;
    final targetMs =
        (_position + delta).inMilliseconds.clamp(0, _duration.inMilliseconds);
    await _player.seek(Duration(milliseconds: targetMs));
  }

  Future<void> _toggleLoop() async {
    final next = !_loop;
    setState(() => _loop = next);
    await _player.setReleaseMode(next ? ReleaseMode.loop : ReleaseMode.stop);
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _playbackRate = speed);
    await _player.setPlaybackRate(speed);
  }

  void _navigateTrack(int delta) {
    if (_playlist.length <= 1) return;
    final next = (_currentIndex + delta).clamp(0, _playlist.length - 1);
    if (next == _currentIndex) return;
    setState(() => _currentIndex = next);
    _loadAndPlay();
  }

  @override
  Widget build(BuildContext context) {
    final hasSiblings = !_isArchive && _playlist.length > 1;
    final canPrev = hasSiblings && _currentIndex > 0;
    final canNext = hasSiblings && _currentIndex < _playlist.length - 1;
    final ext = p.extension(_title).replaceFirst('.', '').toUpperCase();
    final maxMs =
        _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final sliderValue =
        (_draggingSlider ? _dragValueMs : _position.inMilliseconds.toDouble())
            .clamp(0.0, maxMs);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          hasSiblings
              ? 'Audio (${_currentIndex + 1}/${_playlist.length})'
              : 'Reproductor de audio',
        ),
        actions: [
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
      ),
      body: _loading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppPalette.rustPrimary),
                  SizedBox(height: 14),
                  Text('Preparando pista de audio...'),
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
                          Icons.music_off_rounded,
                          size: 56,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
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
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  children: [
                    AudioArtworkCard(isPlaying: _isPlaying, extensionLabel: ext),
                    const SizedBox(height: 24),
                    Text(
                      _title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (_fileSizeBytes != null) formatBytes(_fileSizeBytes!),
                        if (_isArchive) 'Temporal desde comprimido',
                      ].join(' · '),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 26),
                    AudioControlsCard(
                      sliderValueMs: sliderValue,
                      maxDurationMs: maxMs,
                      duration: _duration,
                      isPlaying: _isPlaying,
                      loop: _loop,
                      playbackRate: _playbackRate,
                      speeds: _speeds,
                      hasSiblings: hasSiblings,
                      canPrev: canPrev,
                      canNext: canNext,
                      onSeekStart: (val) => setState(() {
                        _draggingSlider = true;
                        _dragValueMs = val;
                      }),
                      onSeekChange: (val) => setState(() => _dragValueMs = val),
                      onSeekEnd: (val) async {
                        setState(() => _draggingSlider = false);
                        await _player.seek(Duration(milliseconds: val.round()));
                      },
                      onTogglePlayPause: _togglePlayPause,
                      onSeekBy: _seekBy,
                      onPrevTrack: () => _navigateTrack(-1),
                      onNextTrack: () => _navigateTrack(1),
                      onToggleLoop: _toggleLoop,
                      onSelectSpeed: _setSpeed,
                    ),
                    const SizedBox(height: 14),
                    AudioOriginCard(
                      originText: _isArchive
                          ? '${widget.args.archivePath} → ${widget.args.archiveEntryPath}'
                          : (_activeFilePath ?? '—'),
                    ),
                  ],
                ),
    );
  }
}
