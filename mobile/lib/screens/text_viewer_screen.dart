/// Pantalla dedicada del visor y editor nativo de texto impulsado por Rust.
///
/// Coordina la carga paginada UTF-8, búsqueda streaming, edición con guardado
/// atómico y vista previa dentro de comprimidos delegando la UI auxiliar a los
/// submódulos en `screens/text_viewer/`.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/text_viewer/text_viewer_args.dart';
import 'package:rarchiver/screens/text_viewer/text_viewer_panels.dart';
import 'package:rarchiver/screens/text_viewer/text_viewer_viewport.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:share_plus/share_plus.dart';

export 'package:rarchiver/screens/text_viewer/text_viewer_args.dart';

class TextViewerScreen extends StatefulWidget {
  const TextViewerScreen({super.key, required this.args});

  final TextViewerArgs args;

  @override
  State<TextViewerScreen> createState() => _TextViewerScreenState();
}

class _TextViewerScreenState extends State<TextViewerScreen> {
  static const int _pageSizeBytes = 128 * 1024;
  static const int _archivePreviewMaxBytes = 256 * 1024;

  rust.TextFileChunk? _chunk;
  bool _loading = true;
  String? _error;

  // Preferencias de lectura
  bool _wrapLines = true;
  bool _showLineNumbers = true;
  bool _useMonospace = true;
  double _fontSize = 13.0;

  // Historial de offsets para paginar hacia atrás con precisión UTF-8
  final List<int> _offsetHistory = [0];

  // Búsqueda streaming en Rust
  bool _searchVisible = false;
  bool _searching = false;
  final TextEditingController _searchController = TextEditingController();
  List<rust.TextSearchHit> _searchHits = const [];
  int? _highlightedLine;

  // Modo edición segura (solo archivos locales UTF-8 <= 2 MB)
  bool _editing = false;
  bool _saving = false;
  bool _dirty = false;
  late final TextEditingController _editorController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _editorController.addListener(_onEditorChanged);
    Future.microtask(() => _loadChunk(offset: 0, recordHistory: false));
  }

  @override
  void dispose() {
    _editorController.removeListener(_onEditorChanged);
    _editorController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onEditorChanged() {
    if (!_editing) return;
    final changed = _editorController.text != (_chunk?.content ?? '');
    if (changed != _dirty && mounted) {
      setState(() => _dirty = changed);
    }
  }

  Future<void> _loadChunk({
    required int offset,
    bool recordHistory = true,
    int? highlightLine,
  }) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final chunk = widget.args.isArchivePreview
          ? await RustService.readArchiveTextPreview(
              archivePath: widget.args.archivePath!,
              entryPath: widget.args.archiveEntryPath!,
              password: widget.args.password,
              maxBytes: _archivePreviewMaxBytes,
            )
          : await RustService.readTextChunk(
              filePath: widget.args.filePath!,
              offset: offset,
              maxBytes: _pageSizeBytes,
            );
      if (!mounted) return;
      setState(() {
        _chunk = chunk;
        _loading = false;
        _highlightedLine = highlightLine;
        if (recordHistory) {
          final start = chunk.startOffset.toInt();
          if (_offsetHistory.isEmpty || _offsetHistory.last != start) {
            _offsetHistory.add(start);
          }
        }
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString();
        _loading = false;
      });
    }
  }

  Future<void> _goPreviousPage() async {
    if (_offsetHistory.length <= 1) {
      await _loadChunk(offset: 0, recordHistory: false);
      return;
    }
    _offsetHistory.removeLast();
    await _loadChunk(offset: _offsetHistory.last, recordHistory: false);
  }

  Future<void> _goNextPage() async {
    final chunk = _chunk;
    if (chunk == null || !chunk.hasMore) return;
    await _loadChunk(offset: chunk.endOffset.toInt(), recordHistory: true);
  }

  Future<void> _runSearch(String query) async {
    if (widget.args.isArchivePreview || widget.args.filePath == null) return;
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _searchHits = const [];
        _highlightedLine = null;
      });
      return;
    }
    setState(() => _searching = true);
    try {
      final hits = await RustService.searchTextInFile(
        filePath: widget.args.filePath!,
        query: trimmed,
        maxResults: 80,
      );
      if (!mounted) return;
      setState(() {
        _searchHits = hits;
        _searching = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => _searching = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al buscar: $err')),
      );
    }
  }

  Future<void> _jumpToHit(rust.TextSearchHit hit) async {
    await _loadChunk(
      offset: hit.byteOffset.toInt(),
      recordHistory: true,
      highlightLine: hit.lineNumber.toInt(),
    );
  }

  void _enterEditMode() {
    final chunk = _chunk;
    if (chunk == null || !chunk.isEditable) return;
    _editorController.text = chunk.content;
    setState(() {
      _editing = true;
      _dirty = false;
      _searchVisible = false;
    });
  }

  Future<bool> _confirmDiscardChanges() async {
    if (!_dirty) return true;
    final discard = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text('Cambios sin guardar'),
        content: const Text(
          '¿Descartar las ediciones realizadas en este archivo?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Seguir editando'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _exitEditMode() async {
    if (!await _confirmDiscardChanges()) return;
    if (!mounted) return;
    setState(() {
      _editing = false;
      _dirty = false;
    });
  }

  Future<void> _saveFile() async {
    final path = widget.args.filePath;
    if (path == null || _saving) return;
    setState(() => _saving = true);
    try {
      final report = await RustService.saveTextFile(
        filePath: path,
        content: _editorController.text,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _editing = false;
        _dirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Guardado (${formatBytes(report.bytesWritten.toInt())} · ${report.lineCount} líneas)',
          ),
        ),
      );
      _offsetHistory
        ..clear()
        ..add(0);
      await _loadChunk(offset: 0, recordHistory: false);
    } catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar: $err')),
      );
    }
  }

  void _openDisplaySettings() {
    showTextDisplaySettingsSheet(
      context: context,
      fontSize: _fontSize,
      showLineNumbers: _showLineNumbers,
      wrapLines: _wrapLines,
      useMonospace: _useMonospace,
      onFontSizeChanged: (val) => setState(() => _fontSize = val),
      onShowLineNumbersChanged: (val) => setState(() => _showLineNumbers = val),
      onWrapLinesChanged: (val) => setState(() => _wrapLines = val),
      onUseMonospaceChanged: (val) => setState(() => _useMonospace = val),
    );
  }

  void _handleMenuAction(String action) {
    final content = _chunk?.content ?? '';
    switch (action) {
      case 'copy':
        Clipboard.setData(ClipboardData(text: content));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Texto visible copiado')),
        );
      case 'share':
        if (widget.args.filePath != null) {
          SharePlus.instance.share(
            ShareParams(files: [XFile(widget.args.filePath!)]),
          );
        }
      case 'external':
        if (widget.args.filePath != null) {
          OpenFilex.open(widget.args.filePath!);
        }
      case 'hash':
        if (widget.args.filePath != null) {
          context.push('/hash', extra: widget.args.filePath);
        }
    }
  }

  Widget _buildEditor() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: TextField(
        controller: _editorController,
        expands: true,
        maxLines: null,
        minLines: null,
        keyboardType: TextInputType.multiline,
        textAlignVertical: TextAlignVertical.top,
        style: TextStyle(
          fontFamily: _useMonospace ? 'monospace' : null,
          fontSize: _fontSize,
          height: 1.48,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.all(6),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chunk = _chunk;
    final theme = Theme.of(context);
    final subtle = theme.colorScheme.onSurfaceVariant;
    final progressPct = (chunk != null && chunk.totalSizeBytes.toInt() > 0)
        ? ((chunk.endOffset.toInt() / chunk.totalSizeBytes.toInt()) * 100)
            .clamp(0, 100)
            .round()
        : 100;

    return PopScope(
      canPop: !_editing || !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscardChanges() && context.mounted) {
          setState(() {
            _editing = false;
            _dirty = false;
          });
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _editing
              ? IconButton(
                  tooltip: 'Cancelar edición',
                  onPressed: _exitEditMode,
                  icon: const Icon(Icons.close_rounded),
                )
              : null,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.args.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              if (chunk != null)
                Text(
                  widget.args.isArchivePreview
                      ? 'Vista previa · ${formatBytes(chunk.totalSizeBytes.toInt())} · ${chunk.encoding}'
                      : '${formatBytes(chunk.totalSizeBytes.toInt())} · ${chunk.encoding} · ${chunk.lineEnding}${_dirty ? " · Sin guardar" : ""}',
                  style: TextStyle(fontSize: 11.5, color: subtle),
                ),
            ],
          ),
          actions: _editing
              ? [
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppPalette.rustPrimary,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: _saving ? null : _saveFile,
                      icon: _saving
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Guardar'),
                    ),
                  ),
                ]
              : [
                  if (!widget.args.isArchivePreview &&
                      chunk != null &&
                      !chunk.isBinary)
                    IconButton(
                      tooltip: 'Buscar en archivo',
                      onPressed: () =>
                          setState(() => _searchVisible = !_searchVisible),
                      icon: Icon(
                        _searchVisible
                            ? Icons.search_off_rounded
                            : Icons.search_rounded,
                      ),
                    ),
                  if (chunk != null && chunk.isEditable)
                    IconButton(
                      tooltip: 'Editar archivo',
                      onPressed: _enterEditMode,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  IconButton(
                    tooltip: 'Opciones de lectura',
                    onPressed: _openDisplaySettings,
                    icon: const Icon(Icons.text_fields_rounded),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Más opciones',
                    onSelected: _handleMenuAction,
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'copy',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.copy_rounded, size: 20),
                          title: Text('Copiar texto visible'),
                        ),
                      ),
                      if (!widget.args.isArchivePreview) ...[
                        const PopupMenuItem(
                          value: 'share',
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.share_rounded, size: 20),
                            title: Text('Compartir archivo'),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'external',
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.open_in_new_rounded, size: 20),
                            title: Text('Abrir con app externa'),
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'hash',
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.fingerprint_rounded, size: 20),
                            title: Text('Verificar hashes'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(
              height: 1,
              color: theme.dividerColor.withValues(alpha: 0.6),
            ),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 46,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 12),
                          Text(_error!, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  )
                : chunk!.isBinary
                    ? TextBinaryNoticeView(
                        args: widget.args,
                        sizeBytes: chunk.totalSizeBytes.toInt(),
                      )
                    : _editing
                        ? _buildEditor()
                        : Column(
                            children: [
                              if (_searchVisible)
                                TextSearchPanel(
                                  controller: _searchController,
                                  searching: _searching,
                                  hits: _searchHits,
                                  highlightedLine: _highlightedLine,
                                  onSearch: _runSearch,
                                  onJumpToHit: _jumpToHit,
                                ),
                              if (chunk.isTruncated)
                                TextTruncationBanner(
                                  progressPct: progressPct,
                                  isArchive: widget.args.isArchivePreview,
                                ),
                              Expanded(
                                child: TextLineViewport(
                                  chunk: chunk,
                                  fontSize: _fontSize,
                                  showLineNumbers: _showLineNumbers,
                                  wrapLines: _wrapLines,
                                  useMonospace: _useMonospace,
                                  highlightedLine: _highlightedLine,
                                ),
                              ),
                            ],
                          ),
        bottomNavigationBar: (!_loading &&
                _error == null &&
                chunk != null &&
                !chunk.isBinary &&
                !_editing &&
                !widget.args.isArchivePreview &&
                (chunk.hasMore || chunk.hasPrevious))
            ? TextPaginationBar(
                startLineNumber: chunk.startLineNumber.toInt(),
                progressPct: progressPct,
                hasPrevious: chunk.hasPrevious,
                hasMore: chunk.hasMore,
                onPrevious: _goPreviousPage,
                onNext: _goNextPage,
              )
            : null,
      ),
    );
  }
}
