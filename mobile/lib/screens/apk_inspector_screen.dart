/// Inspector nativo de paquetes Android (`.apk`) en RArchiver.
///
/// Combina la lectura real del manifiesto Android vía Kotlin (`PackageManager`)
/// con la inspección estructural del contenedor ZIP en Rust (`inspectArchive`)
/// para mostrar icono, paquete, versión, SDKs, ABIs nativas, cantidad de DEX,
/// permisos y accesos rápidos para instalar, explorar contenido ZIP o hashear.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/apk_inspector_service.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/apk_inspector/apk_info_cards.dart';
import 'package:rarchiver/screens/apk_inspector/apk_permissions_section.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:share_plus/share_plus.dart';

class ApkInspectorScreen extends StatefulWidget {
  const ApkInspectorScreen({super.key, required this.apkPath});

  final String apkPath;

  @override
  State<ApkInspectorScreen> createState() => _ApkInspectorScreenState();
}

class _ApkInspectorScreenState extends State<ApkInspectorScreen> {
  bool _loading = true;
  ApkMetadata? _metadata;
  rust.ArchiveSummary? _summary;
  ApkArchiveStats? _stats;
  String? _warning;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _warning = null;
    });

    ApkMetadata? meta;
    rust.ArchiveSummary? summary;
    String? warn;

    final metaFuture = ApkInspectorService.inspectApk(widget.apkPath).catchError(
      (Object err) {
        warn = err.toString();
        throw err;
      },
    );
    final zipFuture = RustService.inspectArchive(widget.apkPath).catchError(
      (Object err) {
        warn = warn == null ? err.toString() : '$warn · $err';
        throw err;
      },
    );

    try {
      meta = await metaFuture;
    } catch (_) {
      // Continuamos para mostrar la inspección ZIP desde Rust si está disponible.
    }
    try {
      summary = await zipFuture;
    } catch (_) {
      // Continuamos para mostrar metadatos Android si están disponibles.
    }

    if (!mounted) return;
    setState(() {
      _metadata = meta;
      _summary = summary;
      _stats = summary != null ? extractApkArchiveStats(summary.entries) : null;
      _warning = warn;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final fileName = p.basename(widget.apkPath);
    final hasAnyData = _metadata != null || _summary != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inspector de APK'),
        actions: [
          IconButton(
            tooltip: 'Verificar hashes',
            onPressed: () => context.push('/hash', extra: widget.apkPath),
            icon: const Icon(Icons.fingerprint_rounded),
          ),
          IconButton(
            tooltip: 'Compartir APK',
            onPressed: () => SharePlus.instance.share(
              ShareParams(files: [XFile(widget.apkPath)]),
            ),
            icon: const Icon(Icons.share_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppPalette.rustPrimary),
                  SizedBox(height: 12),
                  Text('Analizando paquete APK...'),
                ],
              ),
            )
          : !hasAnyData
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.android_rounded,
                          size: 56,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _warning ?? 'No se pudo inspeccionar el archivo APK.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppPalette.rustPrimary,
                          ),
                          onPressed: _load,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                  children: [
                    if (_warning != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          color: Colors.amber.withValues(alpha: 0.12),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              _warning!,
                              style: const TextStyle(
                                color: Colors.amber,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ApkHeaderCard(fileName: fileName, metadata: _metadata),
                    const SizedBox(height: 8),
                    ApkTechnicalCard(
                      metadata: _metadata,
                      summary: _summary,
                      stats: _stats,
                    ),
                    if (_stats != null) ...[
                      const SizedBox(height: 8),
                      ApkAbisCard(abis: _stats!.abis),
                    ],
                    if (_metadata != null) ...[
                      const SizedBox(height: 8),
                      ApkPermissionsSection(permissions: _metadata!.permissions),
                    ],
                  ],
                ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/archive', extra: widget.apkPath),
                  icon: const Icon(Icons.folder_zip_rounded),
                  label: const Text('Explorar ZIP'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppPalette.apk,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => OpenFilex.open(widget.apkPath),
                  icon: const Icon(Icons.install_mobile_rounded),
                  label: const Text(
                    'Instalar',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
