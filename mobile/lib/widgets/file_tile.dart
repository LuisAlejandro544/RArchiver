/// Widgets reutilizables de archivo/carpeta en modo Lista y Cuadrícula.
///
/// Diseño ligero y moderno: en lista evita bordes dobles pesados para mostrar
/// más elementos con jerarquía tipográfica nítida; en cuadrícula usa tarjetas
/// compactas con superficies suaves.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class FileListTile extends StatelessWidget {
  const FileListTile({
    super.key,
    required this.entry,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onMorePressed,
  });

  final rust.FileEntry entry;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMorePressed;

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(entry.category);
    final icon = categoryIcon(entry.category);
    final subtitle = entry.isDir
        ? '${formatItemCount(entry.itemCount?.toInt())} · ${formatUnixDate(entry.modifiedUnixSecs)}'
        : '${formatBytes(entry.sizeBytes.toInt())} · ${formatUnixDate(entry.modifiedUnixSecs)}';

    return Material(
      color: selected
          ? AppPalette.rustPrimary.withValues(alpha: 0.11)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: selected ? AppPalette.rustBright : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 9, 6, 9),
                child: Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, color: color, size: 22),
                        ),
                        if (selected)
                          Positioned(
                            right: -3,
                            bottom: -3,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: AppPalette.rustPrimary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context).scaffoldBackgroundColor,
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              if (entry.fileExt.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    entry.fileExt.toUpperCase(),
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (selectionMode)
                      Checkbox(
                        value: selected,
                        activeColor: AppPalette.rustPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                        onChanged: (_) => onLongPress(),
                      )
                    else
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Acciones',
                        onPressed: onMorePressed,
                        icon: Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(indent: 69, endIndent: 14, height: 1),
            ],
          ),
        ),
      ),
    );
  }
}

class FileGridCard extends StatelessWidget {
  const FileGridCard({
    super.key,
    required this.entry,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onMorePressed,
  });

  final rust.FileEntry entry;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMorePressed;

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(entry.category);
    final icon = categoryIcon(entry.category);

    return Card(
      margin: EdgeInsets.zero,
      color: selected
          ? AppPalette.rustPrimary.withValues(alpha: 0.14)
          : Theme.of(context).cardTheme.color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? AppPalette.rustBright : Theme.of(context).dividerColor,
          width: selected ? 1.4 : 0.8,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, color: color, size: 22),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(),
                    tooltip: 'Acciones',
                    onPressed: onMorePressed,
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                entry.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                entry.isDir
                    ? formatItemCount(entry.itemCount?.toInt())
                    : formatBytes(entry.sizeBytes.toInt()),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
