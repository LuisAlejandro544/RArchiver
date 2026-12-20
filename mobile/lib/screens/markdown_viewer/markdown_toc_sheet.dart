/// Parser ligero de encabezados Markdown y bottom sheet de índice (TOC).
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

class MarkdownHeading {
  const MarkdownHeading({
    required this.level,
    required this.title,
    required this.lineNumber,
  });

  final int level;
  final String title;
  final int lineNumber;
}

/// Extrae encabezados Markdown (`#`..`######`) ignorando bloques de código cercados.
List<MarkdownHeading> parseMarkdownHeadings(String markdown) {
  final headings = <MarkdownHeading>[];
  final lines = markdown.split('\n');
  bool inCodeBlock = false;
  final regex = RegExp(r'^(#{1,6})\s+(.+)$');

  for (var i = 0; i < lines.length; i++) {
    final trimmed = lines[i].trimLeft();
    if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
      inCodeBlock = !inCodeBlock;
      continue;
    }
    if (inCodeBlock) continue;

    final match = regex.firstMatch(trimmed);
    if (match != null) {
      headings.add(
        MarkdownHeading(
          level: match.group(1)!.length,
          title: match.group(2)!.trim(),
          lineNumber: i + 1,
        ),
      );
    }
  }
  return headings;
}

/// Muestra un bottom sheet con la tabla de contenidos del documento Markdown.
void showMarkdownTocSheet(
  BuildContext context, {
  required List<MarkdownHeading> headings,
}) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.65,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  const Icon(Icons.toc_rounded, color: AppPalette.rustBright),
                  const SizedBox(width: 10),
                  Text(
                    'Índice (${headings.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            if (headings.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No se encontraron encabezados en este documento.'),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: headings.length,
                  itemBuilder: (_, idx) {
                    final h = headings[idx];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.only(
                        left: 16.0 + ((h.level - 1) * 14.0),
                        right: 16,
                      ),
                      leading: Text(
                        'H${h.level}',
                        style: const TextStyle(
                          color: AppPalette.rustBright,
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                      title: Text(
                        h.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight:
                              h.level <= 2 ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      trailing: Text(
                        'L${h.lineNumber}',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                      onTap: () => Navigator.of(ctx).pop(),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
