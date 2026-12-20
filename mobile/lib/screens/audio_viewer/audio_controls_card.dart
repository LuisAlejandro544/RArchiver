/// Panel de controles de reproducción de audio (barra de progreso, salto ±10 s,
/// pistas vecinas, repetición y velocidad).
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

class AudioControlsCard extends StatelessWidget {
  const AudioControlsCard({
    super.key,
    required this.sliderValueMs,
    required this.maxDurationMs,
    required this.duration,
    required this.isPlaying,
    required this.loop,
    required this.playbackRate,
    required this.speeds,
    required this.hasSiblings,
    required this.canPrev,
    required this.canNext,
    required this.onSeekStart,
    required this.onSeekChange,
    required this.onSeekEnd,
    required this.onTogglePlayPause,
    required this.onSeekBy,
    required this.onPrevTrack,
    required this.onNextTrack,
    required this.onToggleLoop,
    required this.onSelectSpeed,
  });

  final double sliderValueMs;
  final double maxDurationMs;
  final Duration duration;
  final bool isPlaying;
  final bool loop;
  final double playbackRate;
  final List<double> speeds;
  final bool hasSiblings;
  final bool canPrev;
  final bool canNext;
  final ValueChanged<double> onSeekStart;
  final ValueChanged<double> onSeekChange;
  final ValueChanged<double> onSeekEnd;
  final VoidCallback onTogglePlayPause;
  final ValueChanged<Duration> onSeekBy;
  final VoidCallback onPrevTrack;
  final VoidCallback onNextTrack;
  final VoidCallback onToggleLoop;
  final ValueChanged<double> onSelectSpeed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          children: [
            Slider(
              value: sliderValueMs,
              min: 0,
              max: maxDurationMs,
              activeColor: AppPalette.rustPrimary,
              onChangeStart: onSeekStart,
              onChanged: onSeekChange,
              onChangeEnd: onSeekEnd,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatDuration(Duration(milliseconds: sliderValueMs.round())),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    formatDuration(duration),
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
                    onPressed: canPrev ? onPrevTrack : null,
                    icon: const Icon(Icons.skip_previous_rounded, size: 30),
                  ),
                IconButton(
                  tooltip: 'Retroceder 10 s',
                  onPressed: () => onSeekBy(const Duration(seconds: -10)),
                  icon: const Icon(Icons.replay_10_rounded, size: 28),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.rustPrimary,
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(18),
                  ),
                  onPressed: onTogglePlayPause,
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 34,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  tooltip: 'Adelantar 10 s',
                  onPressed: () => onSeekBy(const Duration(seconds: 10)),
                  icon: const Icon(Icons.forward_10_rounded, size: 28),
                ),
                if (hasSiblings)
                  IconButton(
                    tooltip: 'Siguiente pista',
                    onPressed: canNext ? onNextTrack : null,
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
                  isSelected: loop,
                  selectedIcon: const Icon(
                    Icons.repeat_one_rounded,
                    color: AppPalette.rustBright,
                  ),
                  onPressed: onToggleLoop,
                  icon: const Icon(Icons.repeat_rounded),
                ),
                const SizedBox(width: 12),
                PopupMenuButton<double>(
                  tooltip: 'Velocidad de reproducción',
                  initialValue: playbackRate,
                  onSelected: onSelectSpeed,
                  itemBuilder: (_) => speeds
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
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.speed_rounded, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          '${playbackRate}x',
                          style: const TextStyle(fontWeight: FontWeight.w600),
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
    );
  }
}
