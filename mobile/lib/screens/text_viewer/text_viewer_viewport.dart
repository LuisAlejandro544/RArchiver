/// Viewport virtualizado de líneas para el visor nativo de texto.
///
/// Renderiza únicamente las líneas visibles con `ListView.builder`, soporta
/// números de línea, resaltado de coincidencia y scroll horizontal opcional.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class TextLineViewport extends StatelessWidget {
  const TextLineViewport({
    super.key,
    required this.chunk,
    required this.fontSize,
    required this.showLineNumbers,
    required this.wrapLines,
    required this.useMonospace,
    this.highlightedLine,
  });

  final rust.TextFileChunk chunk;
  final double fontSize;
  final bool showLineNumbers;
  final bool wrapLines;
  final bool useMonospace;
  final int? highlightedLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
    final gutterWidth = (maxLineDigits * (fontSize * 0.72) + 18).clamp(36.0, 76.0);
    final textStyle = TextStyle(
      fontFamily: useMonospace ? 'monospace' : null,
      fontSize: fontSize,
      height: 1.48,
      color: theme.colorScheme.onSurface,
    );

    final listView = ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: lines.length,
      itemBuilder: (context, idx) {
        final lineNum = startLine + idx;
        final isMatch = highlightedLine == lineNum;
        return Container(
          color: isMatch
              ? AppPalette.rustPrimary.withValues(alpha: 0.22)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showLineNumbers)
                SizedBox(
                  width: gutterWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      '$lineNum',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: (fontSize - 1.5).clamp(9.0, 18.0),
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

    if (wrapLines) return listView;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 1400,
        child: listView,
      ),
    );
  }
}
