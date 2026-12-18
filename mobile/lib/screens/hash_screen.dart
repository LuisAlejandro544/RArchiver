/// Pantalla verificadora de integridad criptográfica y checksums en Rust.
///
/// Calcula CRC32, MD5, SHA-256 y BLAKE3 en streaming y permite pegar un hash
/// oficial (por ejemplo, de un APK o ISO) para confirmar si coincide.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class HashScreen extends StatefulWidget {
  const HashScreen({super.key, required this.filePath});

  final String filePath;

  @override
  State<HashScreen> createState() => _HashScreenState();
}

class _HashScreenState extends State<HashScreen> {
  final _expectedController = TextEditingController();
  rust.FileHashReport? _report;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_calculate);
  }

  @override
  void dispose() {
    _expectedController.dispose();
    super.dispose();
  }

  Future<void> _calculate() async {
    try {
      final res = await RustService.computeFileHashes(widget.filePath);
      if (!mounted) return;
      setState(() {
        _report = res;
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

  bool? _matchesExpected(rust.FileHashReport report) {
    final cleaned = _expectedController.text.trim().toLowerCase();
    if (cleaned.isEmpty) return null;
    return report.crc32 == cleaned ||
        report.md5 == cleaned ||
        report.sha256 == cleaned ||
        report.blake3 == cleaned;
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final match = report != null ? _matchesExpected(report) : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Verificar integridad')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: AppPalette.tealAccent,
                          child: Icon(Icons.fingerprint_rounded, color: Colors.white),
                        ),
                        title: Text(p.basename(widget.filePath)),
                        subtitle: Text(
                          '${formatBytes(report!.fileSizeBytes.toInt())} · Calculado en una sola lectura',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _expectedController,
                      decoration: const InputDecoration(
                        labelText: 'Comparar con hash esperado',
                        hintText: 'Pega CRC32, MD5, SHA-256 o BLAKE3',
                        prefixIcon: Icon(Icons.verified_rounded),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (match != null) ...[
                      const SizedBox(height: 10),
                      Card(
                        color: (match ? AppPalette.apk : Colors.redAccent)
                            .withValues(alpha: 0.16),
                        child: ListTile(
                          leading: Icon(
                            match ? Icons.check_circle_rounded : Icons.cancel_rounded,
                            color: match ? AppPalette.apk : Colors.redAccent,
                          ),
                          title: Text(
                            match
                                ? 'Coincidencia exacta: archivo íntegro'
                                : 'No coincide con ninguno de los hashes',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _HashTile(label: 'CRC32', value: report.crc32),
                    _HashTile(label: 'MD5', value: report.md5),
                    _HashTile(label: 'SHA-256', value: report.sha256),
                    _HashTile(label: 'BLAKE3', value: report.blake3),
                  ],
                ),
    );
  }
}

class _HashTile extends StatelessWidget {
  const _HashTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: ListTile(
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: SelectableText(
          value,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
        ),
        trailing: IconButton(
          tooltip: 'Copiar $label',
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$label copiado al portapapeles')),
            );
          },
          icon: const Icon(Icons.copy_rounded),
        ),
      ),
    );
  }
}
