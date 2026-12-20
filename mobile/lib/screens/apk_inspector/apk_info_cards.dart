/// Tarjetas modulares de información principal, métricas SDK y ABIs para el inspector APK.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/apk_inspector_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class ApkHeaderCard extends StatelessWidget {
  const ApkHeaderCard({
    super.key,
    required this.fileName,
    required this.metadata,
  });

  final String fileName;
  final ApkMetadata? metadata;

  @override
  Widget build(BuildContext context) {
    final iconBytes = metadata?.iconBytes;
    final title = metadata?.appName ?? fileName;
    final pkg = metadata?.packageName ?? 'Paquete no disponible';
    final versionLabel = metadata != null
        ? 'v${metadata!.versionName} (${metadata!.versionCode})'
        : 'Sin información de versión';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppPalette.apk.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppPalette.apk.withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: iconBytes != null
                  ? Image.memory(iconBytes, fit: BoxFit.cover)
                  : const Icon(
                      Icons.android_rounded,
                      color: AppPalette.apk,
                      size: 34,
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: pkg));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Nombre de paquete copiado')),
                      );
                    },
                    child: Text(
                      pkg,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            color: AppPalette.tealAccent,
                          ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    versionLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppPalette.rustBright,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ApkTechnicalCard extends StatelessWidget {
  const ApkTechnicalCard({
    super.key,
    required this.metadata,
    required this.summary,
    required this.stats,
  });

  final ApkMetadata? metadata;
  final rust.ArchiveSummary? summary;
  final ApkArchiveStats? stats;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      if (metadata != null && metadata!.minSdk > 0)
        ('SDK mínimo', 'API ${metadata!.minSdk}'),
      if (metadata != null && metadata!.targetSdk > 0)
        ('SDK objetivo', 'API ${metadata!.targetSdk}'),
      if (summary != null) ...[
        ('Tamaño APK', formatBytes(summary!.archiveSizeBytes.toInt())),
        (
          'Tamaño descomprimido',
          formatBytes(summary!.totalUncompressedBytes.toInt()),
        ),
        ('Entradas internas', '${summary!.totalEntries.toInt()}'),
      ],
      if (stats != null) ...[
        ('Archivos DEX', '${stats!.dexCount}'),
        ('Firma detectada', stats!.hasSignature ? 'Sí (META-INF)' : 'No encontrada'),
        ('Recursos (arsc)', stats!.hasResourcesArsc ? 'Incluidos' : 'No encontrados'),
      ],
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.analytics_outlined, size: 18, color: AppPalette.rustBright),
                SizedBox(width: 8),
                Text(
                  'Información técnica',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      value,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ApkAbisCard extends StatelessWidget {
  const ApkAbisCard({super.key, required this.abis});

  final List<String> abis;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.memory_rounded, size: 18, color: AppPalette.tealAccent),
                SizedBox(width: 8),
                Text(
                  'Arquitecturas nativas (ABI)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (abis.isEmpty)
              Text(
                'Sin librerías nativas (.so) — APK universal de bytecode',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final abi in abis)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppPalette.tealAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppPalette.tealAccent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        abi,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.tealAccent,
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
