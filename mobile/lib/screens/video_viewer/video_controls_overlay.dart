/// Superposición de controles para el reproductor nativo de video.
///
/// Incluye barra superior (título, hash, compartir), controles centrales
/// (anterior, -10s, reproducir/pausa, +10s, siguiente) y barra inferior
/// (progreso, velocidad, bucle, silencio y pantalla completa).
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

class VideoControlsOverlay extends StatelessWidget {
  const VideoControlsOverlay({
    super.key,
    required this.visible,
    required this.title,
    required this.subtitle,
    required this.isPlaying,
    required this.isMuted,
    required this.isLooping,
    required this.isFullscreen,
    required this.playbackSpeed,
    required this.speeds,
    required this.position,
    required this.duration,
    required this.isArchive,
    required this.canPrev,
    required this.canNext,
    required this.onBack,
    required this.onTogglePlay,
    required this.onSeekBy,
    required this.onSeekTo,
    required this.onPrev,
    required this.onNext,
    required this.onToggleMute,
    required this.onToggleLoop,
    required this.onSelectSpeed,
    required this.onToggleFullscreen,
    this.onHash,
    this.onShare,
  });

  final bool visible;
  final String title;
  final String subtitle;
  final bool isPlaying;
  final bool isMuted;
  final bool isLooping;
  final bool isFullscreen;
  final double playbackSpeed;
  final List<double> speeds;
  final Duration position;
  final Duration duration;
  final bool isArchive;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onBack;
  final VoidCallback onTogglePlay;
  final ValueChanged<Duration> onSeekBy;
  final ValueChanged<Duration> onSeekTo;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleLoop;
  final ValueChanged<double> onSelectSpeed;
  final VoidCallback onToggleFullscreen;
  final VoidCallback? onHash;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0;
    final currentMs = position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 220),
        opacity: visible ? 1.0 : 0.0,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xC80A0C10),
                Color(0x330A0C10),
                Color(0x330A0C10),
                Color(0xD80A0C10),
              ],
              stops: [0.0, 0.25, 0.72, 1.0],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                // Barra superior
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Volver',
                        color: Colors.white,
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (subtitle.isNotEmpty)
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!isArchive && onHash != null)
                        IconButton(
                          tooltip: 'Verificar hashes',
                          color: Colors.white,
                          onPressed: onHash,
                          icon: const Icon(Icons.fingerprint_rounded),
                        ),
                      if (!isArchive && onShare != null)
                        IconButton(
                          tooltip: 'Compartir',
                          color: Colors.white,
                          onPressed: onShare,
                          icon: const Icon(Icons.share_rounded),
                        ),
                    ],
                  ),
                ),

                const Spacer(),

                // Controles centrales de transporte
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (canPrev || canNext)
                      IconButton(
                        tooltip: 'Video anterior',
                        iconSize: 32,
                        color: canPrev ? Colors.white : Colors.white38,
                        onPressed: canPrev ? onPrev : null,
                        icon: const Icon(Icons.skip_previous_rounded),
                      ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Retroceder 10 segundos',
                      iconSize: 34,
                      color: Colors.white,
                      onPressed: () => onSeekBy(const Duration(seconds: -10)),
                      icon: const Icon(Icons.replay_10_rounded),
                    ),
                    const SizedBox(width: 14),
                    Material(
                      color: AppPalette.rustPrimary,
                      shape: const CircleBorder(),
                      elevation: 4,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onTogglePlay,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Icon(
                            isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 38,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    IconButton(
                      tooltip: 'Avanzar 10 segundos',
                      iconSize: 34,
                      color: Colors.white,
                      onPressed: () => onSeekBy(const Duration(seconds: 10)),
                      icon: const Icon(Icons.forward_10_rounded),
                    ),
                    const SizedBox(width: 8),
                    if (canPrev || canNext)
                      IconButton(
                        tooltip: 'Video siguiente',
                        iconSize: 32,
                        color: canNext ? Colors.white : Colors.white38,
                        onPressed: canNext ? onNext : null,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                  ],
                ),

                const Spacer(),

                // Barra inferior de progreso y ajustes rápidos
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppPalette.rustBright,
                          inactiveTrackColor: Colors.white24,
                          thumbColor: AppPalette.rustPrimary,
                          overlayColor: AppPalette.rustPrimary.withValues(alpha: 0.25),
                          trackHeight: 3.5,
                        ),
                        child: Slider(
                          value: currentMs,
                          min: 0.0,
                          max: maxMs,
                          onChanged: (value) =>
                              onSeekTo(Duration(milliseconds: value.round())),
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            '${formatDuration(position)} / ${formatDuration(duration)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          PopupMenuButton<double>(
                            tooltip: 'Velocidad',
                            initialValue: playbackSpeed,
                            onSelected: onSelectSpeed,
                            itemBuilder: (_) => [
                              for (final s in speeds)
                                PopupMenuItem(
                                  value: s,
                                  child: Text('${s}x'),
                                ),
                            ],
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white12,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${playbackSpeed}x',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: isLooping ? 'Desactivar bucle' : 'Activar bucle',
                            color: isLooping ? AppPalette.rustBright : Colors.white70,
                            onPressed: onToggleLoop,
                            icon: const Icon(Icons.repeat_rounded, size: 22),
                          ),
                          IconButton(
                            tooltip: isMuted ? 'Activar audio' : 'Silenciar',
                            color: Colors.white70,
                            onPressed: onToggleMute,
                            icon: Icon(
                              isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              size: 22,
                            ),
                          ),
                          IconButton(
                            tooltip: isFullscreen
                                ? 'Salir de pantalla completa'
                                : 'Pantalla completa',
                            color: Colors.white,
                            onPressed: onToggleFullscreen,
                            icon: Icon(
                              isFullscreen
                                  ? Icons.fullscreen_exit_rounded
                                  : Icons.fullscreen_rounded,
                              size: 24,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
