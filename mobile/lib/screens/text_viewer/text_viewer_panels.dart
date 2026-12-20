/// Paneles auxiliares del visor nativo de texto:
/// - `TextSearchPanel`: buscador streaming en Rust con chips de coincidencia.
/// - `TextTruncationBanner`: aviso de paginación o vista previa limitada.
/// - `TextPaginationBar`: navegación Anterior / Siguiente por ventanas UTF-8.
/// - `TextBinaryNoticeView`: salida amigable cuando el archivo es binario.
/// - `showTextDisplaySettingsSheet`: hoja modal de fuente, ajuste y números de línea.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/screens/text_viewer/text_viewer_args.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class TextSearchPanel extends StatelessWidget {
  const TextSearchPanel({
    super.key,
    required this.controller,
    required this.searching,
    required this.hits,
    required this.highlightedLine,
    required this.onSearch,
    required this.onJumpToHit,
  });

  final TextEditingController controller;
  final bool searching;
  final List<rust.TextSearchHit> hits;
  final int? highlightedLine;
  final ValueChanged<String> onSearch;
  final ValueChanged<rust.TextSearchHit> onJumpToHit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                  controller: controller,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Buscar en todo el archivo (Rust streaming)...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                  ),
                  onSubmitted: onSearch,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppPalette.rustPrimary,
                  minimumSize: const Size(52, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: searching ? null : () => onSearch(controller.text),
                child: searching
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
          if (hits.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: hits.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, idx) {
                  final hit = hits[idx];
                  final active = highlightedLine == hit.lineNumber.toInt();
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
                    onPressed: () => onJumpToHit(hit),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class TextTruncationBanner extends StatelessWidget {
  const TextTruncationBanner({
    super.key,
    required this.progressPct,
    required this.isArchive,
  });

  final int progressPct;
  final bool isArchive;

  @override
  Widget build(BuildContext context) {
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
}

class TextPaginationBar extends StatelessWidget {
  const TextPaginationBar({
    super.key,
    required this.startLineNumber,
    required this.progressPct,
    required this.hasPrevious,
    required this.hasMore,
    required this.onPrevious,
    required this.onNext,
  });

  final int startLineNumber;
  final int progressPct;
  final bool hasPrevious;
  final bool hasMore;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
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
              onPressed: hasPrevious ? onPrevious : null,
              icon: const Icon(Icons.chevron_left_rounded, size: 18),
              label: const Text('Anterior'),
            ),
            Expanded(
              child: Text(
                'Lín. $startLineNumber+ · $progressPct%',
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
              onPressed: hasMore ? onNext : null,
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
              label: const Text('Siguiente'),
            ),
          ],
        ),
      ),
    );
  }
}

class TextBinaryNoticeView extends StatelessWidget {
  const TextBinaryNoticeView({
    super.key,
    required this.args,
    required this.sizeBytes,
  });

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

void showTextDisplaySettingsSheet({
  required BuildContext context,
  required double fontSize,
  required bool showLineNumbers,
  required bool wrapLines,
  required bool useMonospace,
  required ValueChanged<double> onFontSizeChanged,
  required ValueChanged<bool> onShowLineNumbersChanged,
  required ValueChanged<bool> onWrapLinesChanged,
  required ValueChanged<bool> onUseMonospaceChanged,
}) {
  var localFontSize = fontSize;
  var localLineNumbers = showLineNumbers;
  var localWrapLines = wrapLines;
  var localMonospace = useMonospace;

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
                      '${localFontSize.round()} px',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppPalette.rustBright,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: localFontSize,
                  min: 10,
                  max: 22,
                  divisions: 12,
                  activeColor: AppPalette.rustPrimary,
                  onChanged: (val) {
                    setSheetState(() => localFontSize = val);
                    onFontSizeChanged(val);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: localLineNumbers,
                  activeThumbColor: AppPalette.rustPrimary,
                  title: const Text('Números de línea'),
                  onChanged: (val) {
                    setSheetState(() => localLineNumbers = val);
                    onShowLineNumbersChanged(val);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: localWrapLines,
                  activeThumbColor: AppPalette.rustPrimary,
                  title: const Text('Ajuste de línea automático'),
                  onChanged: (val) {
                    setSheetState(() => localWrapLines = val);
                    onWrapLinesChanged(val);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: localMonospace,
                  activeThumbColor: AppPalette.rustPrimary,
                  title: const Text('Tipografía monoespaciada (código)'),
                  onChanged: (val) {
                    setSheetState(() => localMonospace = val);
                    onUseMonospaceChanged(val);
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
