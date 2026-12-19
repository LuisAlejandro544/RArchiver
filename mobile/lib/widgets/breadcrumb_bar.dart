/// Barra horizontal de ruta (breadcrumbs) compacta para saltar entre carpetas padre.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

class BreadcrumbBar extends StatelessWidget {
  const BreadcrumbBar({
    super.key,
    required this.currentPath,
    required this.onSegmentTap,
  });

  final String currentPath;
  final ValueChanged<String> onSegmentTap;

  @override
  Widget build(BuildContext context) {
    final segments = currentPath
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: segments.length + 1,
        separatorBuilder: (_, _) => Icon(
          Icons.chevron_right_rounded,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _SegmentChip(
              label: '/',
              isRoot: true,
              isLast: segments.isEmpty,
              onTap: () => onSegmentTap('/'),
            );
          }
          final path = '/${segments.sublist(0, index).join('/')}';
          final isLast = index == segments.length;
          return _SegmentChip(
            label: segments[index - 1],
            isLast: isLast,
            onTap: () => onSegmentTap(path),
          );
        },
      ),
    );
  }
}

class _SegmentChip extends StatelessWidget {
  const _SegmentChip({
    required this.label,
    required this.isLast,
    required this.onTap,
    this.isRoot = false,
  });

  final String label;
  final bool isLast;
  final bool isRoot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
          decoration: BoxDecoration(
            color: isLast
                ? AppPalette.rustPrimary.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: isRoot
              ? Icon(
                  Icons.smartphone_rounded,
                  size: 15,
                  color: isLast
                      ? AppPalette.rustBright
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                )
              : Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isLast ? FontWeight.w700 : FontWeight.w500,
                    color: isLast
                        ? AppPalette.rustBright
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
        ),
      ),
    );
  }
}
