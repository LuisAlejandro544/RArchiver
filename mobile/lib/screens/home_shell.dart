/// Shell principal con barra de navegación inferior de 4 apartados.
///
/// Separa Explorar, Almacenamiento, Favoritos y Tareas en pantallas distintas
/// con un contador visual cuando existen operaciones en curso.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/state/tasks_provider.dart';

class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.child});

  final Widget child;

  int _selectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/storage')) return 1;
    if (location.startsWith('/bookmarks')) return 2;
    if (location.startsWith('/tasks')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = _selectedIndex(context);
    final runningCount = ref
        .watch(tasksProvider)
        .where((t) => t.status == TaskStatus.running)
        .length;

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (dest) {
          switch (dest) {
            case 0:
              context.go('/explorer');
            case 1:
              context.go('/storage');
            case 2:
              context.go('/bookmarks');
            case 3:
              context.go('/tasks');
          }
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
    );
  }
}
