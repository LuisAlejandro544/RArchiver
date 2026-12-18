/// Barra horizontal de ruta (breadcrumbs) para saltar rápido entre carpetas padre.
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

    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: segments.length + 1,
        separatorBuilder: (_, _) => const Icon(
          Icons.chevron_right_rounded,
          size: 18,
        ),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _SegmentChip(
              label: '/',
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
  });

  final String label;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isLast
                ? AppPalette.rustPrimary.withValues(alpha: 0.2)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isLast ? FontWeight.w700 : FontWeight.w500,
              color: isLast ? AppPalette.rustBright : null,
            ),
          ),
        ),
      ),
    );
  }
}
