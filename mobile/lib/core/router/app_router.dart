/// Enrutador multipantalla de RArchiver usando `go_router`.
///
/// Usa un `rootNavigatorKey` explícito y `StatefulShellRoute.indexedStack` para
/// evitar errores de ciclo de vida (`_dependents.isEmpty`) al cambiar de pestaña
/// o abrir pantallas dedicadas (visor de comprimidos, compresor, hashes y ajustes).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rarchiver/screens/apk_inspector_screen.dart';
import 'package:rarchiver/screens/archive_viewer_screen.dart';
import 'package:rarchiver/screens/audio_viewer_screen.dart';
import 'package:rarchiver/screens/bookmarks_screen.dart';
import 'package:rarchiver/screens/compress_screen.dart';
import 'package:rarchiver/screens/explorer_screen.dart';
import 'package:rarchiver/screens/hash_screen.dart';
import 'package:rarchiver/screens/home_shell.dart';
import 'package:rarchiver/screens/image_viewer_screen.dart';
import 'package:rarchiver/screens/licenses_screen.dart';
import 'package:rarchiver/screens/markdown_viewer_screen.dart';
import 'package:rarchiver/screens/settings_screen.dart';
import 'package:rarchiver/screens/storage_screen.dart';
import 'package:rarchiver/screens/tasks_screen.dart';
import 'package:rarchiver/screens/text_viewer_screen.dart';
import 'package:rarchiver/screens/video_viewer_screen.dart';

final GlobalKey<NavigatorState> rootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/explorer',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explorer',
                builder: (context, state) => const ExplorerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/storage',
                builder: (context, state) => const StorageScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/bookmarks',
                builder: (context, state) => const BookmarksScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/tasks',
                builder: (context, state) => const TasksScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/archive',
        builder: (context, state) {
          final path = state.extra as String? ?? '';
          return ArchiveViewerScreen(archivePath: path);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/compress',
        builder: (context, state) {
          final paths = (state.extra as List<String>?) ?? const [];
          return CompressScreen(sourcePaths: paths);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/hash',
        builder: (context, state) {
          final path = state.extra as String? ?? '';
          return HashScreen(filePath: path);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/licenses',
        builder: (context, state) => const LicensesScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/text-viewer',
        builder: (context, state) {
          final args = state.extra is TextViewerArgs
              ? state.extra as TextViewerArgs
              : TextViewerArgs(filePath: state.extra as String?);
          return TextViewerScreen(args: args);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/image-viewer',
        builder: (context, state) {
          final args = state.extra is ImageViewerArgs
              ? state.extra as ImageViewerArgs
              : ImageViewerArgs(filePath: state.extra as String?);
          return ImageViewerScreen(args: args);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/audio-viewer',
        builder: (context, state) {
          final args = state.extra is AudioViewerArgs
              ? state.extra as AudioViewerArgs
              : AudioViewerArgs(filePath: state.extra as String?);
          return AudioViewerScreen(args: args);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/video-viewer',
        builder: (context, state) {
          final args = state.extra is VideoViewerArgs
              ? state.extra as VideoViewerArgs
              : VideoViewerArgs(filePath: state.extra as String?);
          return VideoViewerScreen(args: args);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/markdown-viewer',
        builder: (context, state) {
          final args = state.extra is MarkdownViewerArgs
              ? state.extra as MarkdownViewerArgs
              : MarkdownViewerArgs(filePath: state.extra as String?);
          return MarkdownViewerScreen(args: args);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/apk-inspector',
        builder: (context, state) {
          final path = state.extra as String? ?? '';
          return ApkInspectorScreen(apkPath: path);
        },
      ),
    ],
  );
});
