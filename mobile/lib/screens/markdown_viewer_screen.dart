/// Visor nativo de documentos Markdown (`.md`) en el tema obsidiana/cobre.
///
/// Usa `flutter_markdown_plus` (BSD-3-Clause) para renderizar títulos, tablas,
/// listas y bloques de código leídos desde Rust (`readTextChunk` o
/// `readArchiveTextPreview`), con índice de encabezados y acceso rápido para
/// editar el archivo en `TextViewerScreen`.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/markdown_viewer/markdown_toc_sheet.dart';
import 'package:rarchiver/screens/markdown_viewer/markdown_viewer_args.dart';
import 'package:rarchiver/screens/text_viewer_screen.dart';
import 'package:share_plus/share_plus.dart';

export 'package:rarchiver/screens/markdown_viewer/markdown_viewer_args.dart';

class MarkdownViewerScreen extends StatefulWidget {
  const MarkdownViewerScreen({super.key, required this.args});

  final MarkdownViewerArgs args;

  @override
  State<MarkdownViewerScreen> createState() => _MarkdownViewerScreenState();
}

class _MarkdownViewerScreenState extends State<MarkdownViewerScreen> {
  static const int _maxPreviewBytes = 512 * 1024;

  bool _loading = true;
  String? _error;
  String _content = '';
  int _totalBytes = 0;
  bool _isTruncated = false;
  double _fontScale = 1.0;

  bool get _isArchive => widget.args.isArchivePreview;

  String get _title {
    if (_isArchive) {
      return widget.args.displayName ?? p.basename(widget.args.archiveEntryPath!);
    }
    final path = widget.args.filePath;
    return path == null ? 'Markdown' : p.basename(path);
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadMarkdown);
  }

  Future<void> _loadMarkdown() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final chunk = _isArchive
          ? await RustService.readArchiveTextPreview(
              archivePath: widget.args.archivePath!,
              entryPath: widget.args.archiveEntryPath!,
              password: widget.args.password,
              maxBytes: _maxPreviewBytes,
            )
          : await RustService.readTextChunk(
              filePath: widget.args.filePath ?? '',
              offset: 0,
              maxBytes: _maxPreviewBytes,
            );

      if (!mounted) return;
      setState(() {
        _content = chunk.content;
        _totalBytes = chunk.totalSizeBytes.toInt();
        _isTruncated = chunk.isTruncated;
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

  MarkdownStyleSheet _buildStyleSheet(BuildContext context) {
    final base = Theme.of(context);
    final isDark = base.brightness == Brightness.dark;
    final codeBg = isDark ? AppPalette.darkCard : const Color(0xFFF1EFEA);
    final borderColor = isDark ? AppPalette.darkBorder : AppPalette.lightBorder;
    final textPrimary = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);
    final textMuted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return MarkdownStyleSheet.fromTheme(base).copyWith(
      p: TextStyle(fontSize: 14.5 * _fontScale, height: 1.55, color: textPrimary),
      h1: TextStyle(
        fontSize: 24 * _fontScale,
        fontWeight: FontWeight.w800,
        color: AppPalette.rustBright,
        height: 1.3,
      ),
      h2: TextStyle(
        fontSize: 20 * _fontScale,
        fontWeight: FontWeight.w700,
        color: textPrimary,
        height: 1.35,
      ),
      h3: TextStyle(
        fontSize: 17 * _fontScale,
        fontWeight: FontWeight.w700,
        color: AppPalette.tealAccent,
      ),
      a: const TextStyle(
        color: AppPalette.rustBright,
        decoration: TextDecoration.underline,
      ),
      code: TextStyle(
        backgroundColor: codeBg,
        color: AppPalette.code,
        fontFamily: 'monospace',
        fontSize: 13 * _fontScale,
      ),
      codeblockDecoration: BoxDecoration(
        color: codeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 0.9),
      ),
      codeblockPadding: const EdgeInsets.all(12),
      blockquoteDecoration: BoxDecoration(
        color: AppPalette.rustPrimary.withValues(alpha: 0.08),
        border: const Border(
          left: BorderSide(color: AppPalette.rustPrimary, width: 3.5),
        ),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
      ),
      blockquotePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      blockquote: TextStyle(color: textMuted, fontStyle: FontStyle.italic),
      tableBorder: TableBorder.all(color: borderColor, width: 0.8),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: borderColor, width: 1.0)),
      ),
    );
  }

  void _openInEditor() {
    if (_isArchive) {
      context.push(
        '/text-viewer',
        extra: TextViewerArgs(
          archivePath: widget.args.archivePath,
          archiveEntryPath: widget.args.archiveEntryPath,
          password: widget.args.password,
          displayName: widget.args.displayName,
        ),
      );
    } else {
      context.push(
        '/text-viewer',
        extra: TextViewerArgs(filePath: widget.args.filePath),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final headings = parseMarkdownHeadings(_content);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (!_loading && _error == null)
              Text(
                [
                  'Markdown',
                  if (_totalBytes > 0) formatBytes(_totalBytes),
                  if (_isArchive) 'Solo lectura',
                ].join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Índice de encabezados',
            onPressed: _content.isEmpty
                ? null
                : () => showMarkdownTocSheet(context, headings: headings),
            icon: const Icon(Icons.toc_rounded),
          ),
          IconButton(
            tooltip: _isArchive ? 'Ver código fuente' : 'Editar como texto',
            onPressed: _openInEditor,
            icon: Icon(
              _isArchive ? Icons.code_rounded : Icons.edit_note_rounded,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (value) async {
              switch (value) {
                case 'zoom_in':
                  setState(() => _fontScale = (_fontScale + 0.12).clamp(0.8, 1.6));
                  break;
                case 'zoom_out':
                  setState(() => _fontScale = (_fontScale - 0.12).clamp(0.8, 1.6));
                  break;
                case 'copy':
                  await Clipboard.setData(ClipboardData(text: _content));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Markdown copiado')),
                    );
                  }
                  break;
                case 'hash':
                  if (widget.args.filePath != null) {
                    context.push('/hash', extra: widget.args.filePath);
                  }
                  break;
                case 'share':
                  if (widget.args.filePath != null) {
                    SharePlus.instance.share(
                      ShareParams(files: [XFile(widget.args.filePath!)]),
                    );
                  }
                  break;
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'zoom_in', child: Text('Aumentar fuente')),
              const PopupMenuItem(value: 'zoom_out', child: Text('Reducir fuente')),
              const PopupMenuItem(value: 'copy', child: Text('Copiar contenido')),
              if (!_isArchive && widget.args.filePath != null) ...[
                const PopupMenuItem(value: 'hash', child: Text('Verificar hashes')),
                const PopupMenuItem(value: 'share', child: Text('Compartir archivo')),
              ],
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppPalette.rustPrimary),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.description_outlined,
                          size: 52,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(height: 10),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppPalette.rustPrimary,
                          ),
                          onPressed: _loadMarkdown,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    if (_isTruncated)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        color: AppPalette.rustPrimary.withValues(alpha: 0.14),
                        child: Text(
                          'Vista previa limitada a ${formatBytes(_maxPreviewBytes)}. Abre el editor de texto para ver por bloques.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppPalette.rustBright,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Markdown(
                        data: _content,
                        selectable: true,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                        styleSheet: _buildStyleSheet(context),
                        onTapLink: (text, href, title) {
                          if (href == null || href.isEmpty) return;
                          Clipboard.setData(ClipboardData(text: href));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Enlace copiado: $href')),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}
