/// Reproductor nativo de audio de RArchiver usando `audioplayers` (MIT).
///
/// Reproduce pistas locales directamente mediante el motor multimedia de Android
/// y también permite escuchar archivos de audio almacenados dentro de comprimidos
/// extrayendo únicamente la pista seleccionada a una caché temporal autolimpiable.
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
import 'package:share_plus/share_plus.dart';

/// Argumentos de navegación para el reproductor nativo de audio.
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
        if (!_loop && _playlist.length > 1 && _currentIndex < _playlist.length - 1) {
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
    final previewRoot = Directory(p.join(tempRoot.path, 'rarchiver_audio_preview'));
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
    final targetMs = (_position + delta).inMilliseconds.clamp(0, _duration.inMilliseconds);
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
    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final sliderValue = (_draggingSlider ? _dragValueMs : _position.inMilliseconds.toDouble())
        .clamp(0.0, maxMs);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          hasSiblings ? 'Audio (${_currentIndex + 1}/${_playlist.length})' : 'Reproductor de audio',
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
                    // Tarjeta visual de pista con acento cobre/audio
                    Center(
                      child: Container(
                        width: 210,
                        height: 210,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppPalette.audio.withValues(alpha: 0.28),
                              AppPalette.rustPrimary.withValues(alpha: 0.22),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(
                            color: AppPalette.rustBright.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _isPlaying
                                  ? Icons.graphic_eq_rounded
                                  : Icons.audiotrack_rounded,
                              size: 84,
                              color: AppPalette.audio,
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black26,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                ext.isEmpty ? 'AUDIO' : ext,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.1,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                        child: Column(
                          children: [
                            Slider(
                              value: sliderValue,
                              min: 0,
                              max: maxMs,
                              activeColor: AppPalette.rustPrimary,
                              onChangeStart: (val) => setState(() {
                                _draggingSlider = true;
                                _dragValueMs = val;
                              }),
                              onChanged: (val) => setState(() => _dragValueMs = val),
                              onChangeEnd: (val) async {
                                setState(() => _draggingSlider = false);
                                await _player.seek(Duration(milliseconds: val.round()));
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    formatDuration(
                                      Duration(milliseconds: sliderValue.round()),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    formatDuration(_duration),
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                if (hasSiblings)
                                  IconButton(
                                    tooltip: 'Pista anterior',
                                    onPressed:
                                        canPrev ? () => _navigateTrack(-1) : null,
                                    icon: const Icon(Icons.skip_previous_rounded, size: 30),
                                  ),
                                IconButton(
                                  tooltip: 'Retroceder 10 s',
                                  onPressed: () =>
                                      _seekBy(const Duration(seconds: -10)),
                                  icon: const Icon(Icons.replay_10_rounded, size: 28),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppPalette.rustPrimary,
                                    shape: const CircleBorder(),
                                    padding: const EdgeInsets.all(18),
                                  ),
                                  onPressed: _togglePlayPause,
                                  child: Icon(
                                    _isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 34,
                                    color: Colors.white,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Adelantar 10 s',
                                  onPressed: () =>
                                      _seekBy(const Duration(seconds: 10)),
                                  icon: const Icon(Icons.forward_10_rounded, size: 28),
                                ),
                                if (hasSiblings)
                                  IconButton(
                                    tooltip: 'Siguiente pista',
                                    onPressed:
                                        canNext ? () => _navigateTrack(1) : null,
                                    icon: const Icon(Icons.skip_next_rounded, size: 30),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton.outlined(
                                  tooltip: 'Repetir pista',
                                  isSelected: _loop,
                                  selectedIcon: const Icon(
                                    Icons.repeat_one_rounded,
                                    color: AppPalette.rustBright,
                                  ),
                                  onPressed: _toggleLoop,
                                  icon: const Icon(Icons.repeat_rounded),
                                ),
                                const SizedBox(width: 12),
                                PopupMenuButton<double>(
                                  tooltip: 'Velocidad de reproducción',
                                  initialValue: _playbackRate,
                                  onSelected: _setSpeed,
                                  itemBuilder: (_) => _speeds
                                      .map(
                                        (s) => PopupMenuItem<double>(
                                          value: s,
                                          child: Text('${s}x'),
                                        ),
                                      )
                                      .toList(),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: Theme.of(context).dividerColor,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.speed_rounded, size: 18),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${_playbackRate}x',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Origen',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isArchive
                                  ? '${widget.args.archivePath} → ${widget.args.archiveEntryPath}'
                                  : (_activeFilePath ?? '—'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
