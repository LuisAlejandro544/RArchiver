/// Barra compacta de pestañas independientes del explorador de archivos.
///
/// Extraída de `explorer_screen.dart` para mantener la pantalla principal
/// enfocada en navegación y acciones.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/state/explorer_provider.dart';

class ExplorerTabsBar extends StatelessWidget {
  const ExplorerTabsBar({
    super.key,
    required this.tabs,
    required this.activeTabIndex,
    required this.onSelectTab,
    required this.onCloseTab,
    required this.onNewTab,
  });

  final List<ExplorerTab> tabs;
  final int activeTabIndex;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onCloseTab;
  final VoidCallback onNewTab;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        itemCount: tabs.length + 1,
        itemBuilder: (context, idx) {
          if (idx == tabs.length) {
            return Padding(
              padding: const EdgeInsets.only(left: 2),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onNewTab,
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Theme.of(context).dividerColor,
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }
          final tab = tabs[idx];
          final active = idx == activeTabIndex;
          return Padding(
            key: ValueKey(tab.id),
            padding: const EdgeInsets.only(right: 6),
            child: Material(
              color: active
                  ? AppPalette.rustPrimary.withValues(alpha: 0.16)
                  : Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onSelectTab(idx),
                child: Container(
                  padding: EdgeInsets.only(
                    left: 12,
                    right: tabs.length > 1 ? 6 : 12,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: active
                          ? AppPalette.rustBright.withValues(alpha: 0.45)
                          : Theme.of(context).dividerColor,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tab.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                          color: active
                              ? AppPalette.rustBright
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (tabs.length > 1) ...[
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: () => onCloseTab(idx),
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: active
                                ? AppPalette.rustBright
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
