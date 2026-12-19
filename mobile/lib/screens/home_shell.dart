/// Shell principal con barra de navegación inferior de 4 apartados.
///
/// Usa `StatefulNavigationShell` directamente para evitar dependencias
/// inestables con `GoRouterState.of(context)` y conservar el estado de cada
/// pestaña (Explorar, Almacenamiento, Favoritos y Tareas).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/storage_paths.dart';
import 'package:rarchiver/state/explorer_provider.dart';
import 'package:rarchiver/state/tasks_provider.dart';

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runningCount = ref
        .watch(tasksProvider)
        .where((t) => t.status == TaskStatus.running)
        .length;
    final explorerState = ref.watch(explorerProvider);
    final explorer = ref.read(explorerProvider.notifier);
    final initialRoot = StoragePaths.resolveInitialDirectory();

    final isOnExplorer = navigationShell.currentIndex == 0;
    final canPopApp = isOnExplorer &&
        !explorerState.hasSelection &&
        !explorerState.isSearching &&
        explorerState.currentPath == initialRoot;

    return PopScope(
      canPop: canPopApp,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (!isOnExplorer) {
          navigationShell.goBranch(0);
        } else if (explorerState.hasSelection) {
          explorer.clearSelection();
        } else if (explorerState.isSearching) {
          explorer.refresh();
        } else if (explorerState.currentPath != initialRoot) {
          explorer.navigateUp();
        }
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerColor.withValues(alpha: 0.65),
                width: 0.7,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: (dest) {
              navigationShell.goBranch(
                dest,
                initialLocation: dest == navigationShell.currentIndex,
              );
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                selectedIcon: Icon(Icons.folder_rounded),
                label: 'Explorar',
              ),
              const NavigationDestination(
                icon: Icon(Icons.pie_chart_outline_rounded),
                selectedIcon: Icon(Icons.pie_chart_rounded),
                label: 'Espacio',
              ),
              const NavigationDestination(
                icon: Icon(Icons.bookmarks_outlined),
                selectedIcon: Icon(Icons.bookmarks_rounded),
                label: 'Favoritos',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: runningCount > 0,
                  label: Text('$runningCount'),
                  child: const Icon(Icons.sync_rounded),
                ),
                selectedIcon: Badge(
                  isLabelVisible: runningCount > 0,
                  label: Text('$runningCount'),
                  child: const Icon(Icons.sync_rounded),
                ),
                label: 'Tareas',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
