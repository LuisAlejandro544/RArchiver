/// Tarjeta informativa de ruta de origen para el reproductor nativo de audio.
library;

import 'package:flutter/material.dart';

class AudioOriginCard extends StatelessWidget {
  const AudioOriginCard({super.key, required this.originText});

  final String originText;

  @override
  Widget build(BuildContext context) {
    return Card(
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
              originText,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
