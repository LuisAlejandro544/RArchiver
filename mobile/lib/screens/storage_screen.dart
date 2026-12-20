/// Pantalla de análisis de almacenamiento usando el escáner paralelo en Rust.
///
/// Presenta una gráfica segmentada de uso por categorías y la lista de los
/// archivos que más espacio ocupan para limpiar rápido desde el teléfono.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/services/storage_paths.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:rarchiver/state/explorer_provider.dart';
import 'package:rarchiver/widgets/crab_magnifier_loader.dart';
import 'package:rarchiver/widgets/storage_gauge_card.dart';

class StorageScreen extends ConsumerStatefulWidget {
  const StorageScreen({super.key});

  @override
  ConsumerState<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends ConsumerState<StorageScreen> {
  rust.StorageAnalysis? _analysis;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_scan);
  }

  Future<void> _scan() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final root = StoragePaths.resolveInitialDirectory();
      final result = await RustService.analyzeStorage(root, topN: 15);
      if (!mounted) return;
      setState(() {
        _analysis = result;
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

  @override
  Widget build(BuildContext context) {
    final analysis = _analysis;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Espacio y categorías'),
        actions: [
          IconButton(
            tooltip: 'Reescanear',
            onPressed: _loading ? null : _scan,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Ajustes',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: _loading
            ? const Center(
                key: ValueKey('storage-loading'),
                child: CrabMagnifierLoader(),
              )
            : _error != null
                ? Center(
                    key: const ValueKey('storage-error'),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!, textAlign: TextAlign.center),
                    ),
                  )
                : analysis == null
                    ? const SizedBox.shrink(key: ValueKey('storage-empty'))
                    : RefreshIndicator(
                        key: const ValueKey('storage-data'),
                        onRefresh: _scan,
                        child: ListView(
                          children: [
                          StorageGaugeCard(analysis: analysis),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 6, 16, 6),
                            child: Text(
                              'Distribución por tipo',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          for (final stat in analysis.categories)
                            Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 4,
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor:
                                      categoryColor(stat.category).withValues(alpha: 0.18),
                                  child: Icon(
                                    categoryIcon(stat.category),
                                    color: categoryColor(stat.category),
                                  ),
                                ),
                                title: Text(categoryLabel(stat.category)),
                                subtitle: Text('${stat.fileCount} archivo(s)'),
                                trailing: Text(
                                  formatBytes(stat.totalBytes.toInt()),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 16, 16, 6),
                            child: Text(
                              'Archivos más pesados',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          for (final file in analysis.largestFiles)
                            Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 4,
                              ),
                              child: ListTile(
                                leading: Icon(
                                  categoryIcon(file.category),
                                  color: categoryColor(file.category),
                                ),
                                title: Text(
                                  file.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  file.path,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Text(
                                  formatBytes(file.sizeBytes.toInt()),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                onTap: () {
                                  if (isArchiveFileName(file.name)) {
                                    context.push('/archive', extra: file.path);
                                  } else {
                                    ref.read(explorerProvider.notifier).navigateTo(
                                          file.path.substring(0, file.path.lastIndexOf('/')),
                                        );
                                    context.go('/explorer');
                                  }
                                },
                              ),
                            ),
                          const SizedBox(height: 24),
                          ],
                        ),
                      ),
      ),
    );
  }
}
