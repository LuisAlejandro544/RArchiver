/// Enrutador multipantalla de RArchiver usando `go_router`.
///
/// Cada apartado principal y herramienta especializada (visor de comprimidos,
/// creador de archivos, verificador de hashes y ajustes) cuenta con su propia
/// pantalla dedicada para evitar mezclar controles en una sola vista.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rarchiver/screens/archive_viewer_screen.dart';
import 'package:rarchiver/screens/bookmarks_screen.dart';
import 'package:rarchiver/screens/compress_screen.dart';
import 'package:rarchiver/screens/explorer_screen.dart';
import 'package:rarchiver/screens/hash_screen.dart';
import 'package:rarchiver/screens/home_shell.dart';
import 'package:rarchiver/screens/settings_screen.dart';
import 'package:rarchiver/screens/storage_screen.dart';
import 'package:rarchiver/screens/tasks_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/explorer',
    routes: [
      ShellRoute(
        builder: (context, state, child) => HomeShell(child: child),
        routes: [
          GoRoute(
            path: '/explorer',
            builder: (context, state) => const ExplorerScreen(),
          ),
          GoRoute(
            path: '/storage',
            builder: (context, state) => const StorageScreen(),
          ),
          GoRoute(
            path: '/bookmarks',
            builder: (context, state) => const BookmarksScreen(),
          ),
          GoRoute(
            path: '/tasks',
            builder: (context, state) => const TasksScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/archive',
        builder: (context, state) {
          final path = state.extra as String? ?? '';
          return ArchiveViewerScreen(archivePath: path);
        },
      ),
      GoRoute(
        path: '/compress',
        builder: (context, state) {
          final paths = (state.extra as List<String>?) ?? const [];
          return CompressScreen(sourcePaths: paths);
        },
      ),
      GoRoute(
        path: '/hash',
        builder: (context, state) {
          final path = state.extra as String? ?? '';
          return HashScreen(filePath: path);
        },
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});
