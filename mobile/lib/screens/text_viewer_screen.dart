/// Pantalla dedicada del visor y editor nativo de texto impulsado por Rust.
///
/// Características clave para móvil:
/// - Lectura paginada por ventanas UTF-8 (no satura RAM con logs grandes).
/// - Detección de archivos binarios con salida amigable.
/// - Búsqueda streaming en Rust con salto directo a la línea coincidente.
/// - Números de línea, ajuste de línea, tamaño de fuente y fuente monoespaciada.
/// - Vista previa directa de archivos dentro de ZIP, 7Z y TAR sin extraer.
/// - Edición segura con guardado atómico para archivos UTF-8 de hasta 2 MB.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:share_plus/share_plus.dart';

/// Parámetros de navegación hacia el visor nativo de texto.
class TextViewerArgs {
  const TextViewerArgs({
    this.filePath,
    this.archivePath,
    this.archiveEntryPath,
    this.password,
    this.displayName,
  });

  final String? filePath;
  final String? archivePath;
  final String? archiveEntryPath;
  final String? password;
  final String? displayName;

  bool get isArchivePreview =>
      archivePath != null && archiveEntryPath != null;

  String get title {
    if (displayName != null && displayName!.isNotEmpty) return displayName!;
    if (archiveEntryPath != null && archiveEntryPath!.isNotEmpty) {
      return p.basename(archiveEntryPath!);
    }
    if (filePath != null && filePath!.isNotEmpty) {
      return p.basename(filePath!);
    }
    return 'Visor de texto';
  }
}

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
    final prevOffset = _offsetHistory.last;
    await _loadChunk(offset: prevOffset, recordHistory: false);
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

  void _showDisplaySettings() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).dividerColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Opciones de lectura',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Tamaño de fuente'),
                      Text(
                        '${_fontSize.round()} px',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppPalette.rustBright,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _fontSize,
                    min: 10,
                    max: 22,
                    divisions: 12,
                    activeColor: AppPalette.rustPrimary,
                    onChanged: (val) {
                      setSheetState(() => _fontSize = val);
                      setState(() => _fontSize = val);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _showLineNumbers,
                    activeThumbColor: AppPalette.rustPrimary,
                    title: const Text('Números de línea'),
                    onChanged: (val) {
                      setSheetState(() => _showLineNumbers = val);
                      setState(() => _showLineNumbers = val);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _wrapLines,
                    activeThumbColor: AppPalette.rustPrimary,
                    title: const Text('Ajuste de línea automático'),
                    onChanged: (val) {
                      setSheetState(() => _wrapLines = val);
                      setState(() => _wrapLines = val);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _useMonospace,
                    activeThumbColor: AppPalette.rustPrimary,
                    title: const Text('Tipografía monoespaciada (código)'),
                    onChanged: (val) {
                      setSheetState(() => _useMonospace = val);
                      setState(() => _useMonospace = val);
                    },
                  ),
                ],
              ),
            ),
          );
        },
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
                    onPressed: _showDisplaySettings,
                    icon: const Icon(Icons.text_fields_rounded),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Más opciones',
                    onSelected: (action) {
                      final content = _chunk?.content ?? '';
                      switch (action) {
                        case 'copy':
                          Clipboard.setData(ClipboardData(text: content));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Texto visible copiado'),
                            ),
                          );
                        case 'share':
                          if (widget.args.filePath != null) {
                            SharePlus.instance.share(
                              ShareParams(
                                files: [XFile(widget.args.filePath!)],
                              ),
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
                    },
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
            child: Divider(height: 1, color: theme.dividerColor.withValues(alpha: 0.6)),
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
                    ? _BinaryNoticeView(
                        args: widget.args,
                        sizeBytes: chunk.totalSizeBytes.toInt(),
                      )
                    : _editing
                        ? _buildEditor()
                        : Column(
                            children: [
                              if (_searchVisible) _buildSearchPanel(theme),
                              if (chunk.isTruncated)
                                _buildTruncationBanner(
                                  theme,
                                  progressPct: progressPct,
                                  isArchive: widget.args.isArchivePreview,
                                ),
                              Expanded(child: _buildTextViewport(chunk, theme)),
                            ],
                          ),
        bottomNavigationBar: (!_loading &&
                _error == null &&
                chunk != null &&
                !chunk.isBinary &&
                !_editing &&
                !widget.args.isArchivePreview &&
                (chunk.hasMore || chunk.hasPrevious))
            ? SafeArea(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border(
                      top: BorderSide(
                        color: theme.dividerColor.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: chunk.hasPrevious ? _goPreviousPage : null,
                        icon: const Icon(Icons.chevron_left_rounded, size: 18),
                        label: const Text('Anterior'),
                      ),
                      Expanded(
                        child: Text(
                          'Lín. ${chunk.startLineNumber}+ · $progressPct%',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppPalette.rustPrimary,
                        ),
                        onPressed: chunk.hasMore ? _goNextPage : null,
                        icon: const Icon(Icons.chevron_right_rounded, size: 18),
                        label: const Text('Siguiente'),
                      ),
                    ],
                  ),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildSearchPanel(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Buscar en todo el archivo (Rust streaming)...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                  ),
                  onSubmitted: _runSearch,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppPalette.rustPrimary,
                  minimumSize: const Size(52, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: _searching
                    ? null
                    : () => _runSearch(_searchController.text),
                child: _searching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Ir'),
              ),
            ],
          ),
          if (_searchHits.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _searchHits.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, idx) {
                  final hit = _searchHits[idx];
                  final active = _highlightedLine == hit.lineNumber.toInt();
                  return ActionChip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: active
                        ? AppPalette.rustPrimary.withValues(alpha: 0.22)
                        : null,
                    side: BorderSide(
                      color: active ? AppPalette.rustBright : theme.dividerColor,
                      width: 0.8,
                    ),
                    label: Text(
                      'L${hit.lineNumber}: ${hit.preview.trim()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: () => _jumpToHit(hit),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTruncationBanner(
    ThemeData theme, {
    required int progressPct,
    required bool isArchive,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      color: AppPalette.rustPrimary.withValues(alpha: 0.12),
      child: Row(
        children: [
          const Icon(
            Icons.bolt_rounded,
            size: 16,
            color: AppPalette.rustBright,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isArchive
                  ? 'Vista previa limitada a los primeros 256 KB sin extraer.'
                  : 'Lectura paginada por bloques en Rust ($progressPct% del archivo).',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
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

  Widget _buildTextViewport(rust.TextFileChunk chunk, ThemeData theme) {
    if (chunk.content.isEmpty) {
      return Center(
        child: Text(
          'El archivo está vacío',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final lines = chunk.content.replaceAll('\r\n', '\n').split('\n');
    final startLine = chunk.startLineNumber.toInt();
    final maxLineDigits = (startLine + lines.length).toString().length;
    final gutterWidth = (maxLineDigits * (_fontSize * 0.72) + 18).clamp(36.0, 76.0);
    final textStyle = TextStyle(
      fontFamily: _useMonospace ? 'monospace' : null,
      fontSize: _fontSize,
      height: 1.48,
      color: theme.colorScheme.onSurface,
    );

    final listView = ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: lines.length,
      itemBuilder: (context, idx) {
        final lineNum = startLine + idx;
        final isMatch = _highlightedLine == lineNum;
        return Container(
          color: isMatch
              ? AppPalette.rustPrimary.withValues(alpha: 0.22)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_showLineNumbers)
                SizedBox(
                  width: gutterWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      '$lineNum',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: (_fontSize - 1.5).clamp(9.0, 18.0),
                        height: 1.58,
                        color: isMatch
                            ? AppPalette.rustBright
                            : theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: SelectableText(
                  lines[idx].isEmpty ? ' ' : lines[idx],
                  style: textStyle,
                ),
              ),
            ],
          ),
        );
      },
    );

    if (_wrapLines) return listView;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 1400,
        child: listView,
      ),
    );
  }
}

class _BinaryNoticeView extends StatelessWidget {
  const _BinaryNoticeView({required this.args, required this.sizeBytes});

  final TextViewerArgs args;
  final int sizeBytes;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppPalette.code.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.memory_rounded,
                    size: 30,
                    color: AppPalette.code,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Archivo binario detectado',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  '${args.title} (${formatBytes(sizeBytes)}) contiene bytes no legibles como texto plano.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (!args.isArchivePreview && args.filePath != null) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              context.push('/hash', extra: args.filePath),
                          icon: const Icon(Icons.fingerprint_rounded, size: 18),
                          label: const Text('Hashes'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppPalette.rustPrimary,
                          ),
                          onPressed: () => OpenFilex.open(args.filePath!),
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: const Text('Abrir fuera'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
