/// Tarjeta gráfica de almacenamiento con barra segmentada por categorías.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class StorageGaugeCard extends StatelessWidget {
  const StorageGaugeCard({
    super.key,
    required this.analysis,
  });

  final rust.StorageAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final total = analysis.totalBytes.toInt();
    final safeTotal = total > 0 ? total : 1;

    return Card(
      margin: const EdgeInsets.all(14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppPalette.rustPrimary, AppPalette.rustBright],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.pie_chart_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatBytes(total),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${analysis.scannedFiles} archivos en ${analysis.scannedDirs} carpetas',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 16,
                child: Row(
                  children: analysis.categories.isEmpty
                      ? [
                          Expanded(
                            child: Container(
                              color: Theme.of(context).dividerColor,
                            ),
                          ),
                        ]
                      : analysis.categories.map((stat) {
                          final flex = ((stat.totalBytes.toInt() / safeTotal) * 1000)
                              .round()
                              .clamp(12, 1000);
                          return Expanded(
                            flex: flex,
                            child: Container(
                              color: categoryColor(stat.category),
                              margin: const EdgeInsets.only(right: 1.5),
                            ),
                          );
                        }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: analysis.categories.take(6).map((stat) {
                final color = categoryColor(stat.category);
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${categoryLabel(stat.category)} (${formatBytes(stat.totalBytes.toInt())})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
