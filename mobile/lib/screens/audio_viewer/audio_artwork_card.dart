/// Tarjeta visual de pista activa con insignia de formato en el reproductor de audio.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

class AudioArtworkCard extends StatelessWidget {
  const AudioArtworkCard({
    super.key,
    required this.isPlaying,
    required this.extensionLabel,
  });

  final bool isPlaying;
  final String extensionLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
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
              isPlaying ? Icons.graphic_eq_rounded : Icons.audiotrack_rounded,
              size: 84,
              color: AppPalette.audio,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                extensionLabel.isEmpty ? 'AUDIO' : extensionLabel,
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
    );
  }
}
