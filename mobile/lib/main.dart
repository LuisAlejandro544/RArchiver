/// Punto de entrada de RArchiver en Flutter.
///
/// Inicializa primero el núcleo nativo en Rust (`librarchiver_core.so`) y luego
/// arranca la aplicación envuelta en `ProviderScope` con temas claro/oscuro.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rarchiver/core/router/app_router.dart';
import 'package:rarchiver/core/services/incoming_intent_service.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/state/settings_provider.dart';
import 'package:rarchiver/widgets/crab_folder_splash.dart';
import 'package:rarchiver/widgets/debug_monitor_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustService.ensureInitialized();
  runApp(const ProviderScope(child: RArchiverApp()));
}

class RArchiverApp extends ConsumerStatefulWidget {
  const RArchiverApp({super.key});

  @override
  ConsumerState<RArchiverApp> createState() => _RArchiverAppState();
}

class _RArchiverAppState extends ConsumerState<RArchiverApp> {
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      IncomingIntentService.initialize(
        onArchiveReceived: (path) {
          if (!mounted) return;
          ref.read(appRouterProvider).push('/archive', extra: path);
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final settings = ref.watch(settingsProvider);

    return MaterialApp.router(
      title: 'RArchiver',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          children: [
            if (child != null) child,
            if (settings.showDebugMonitor) const DebugMonitorOverlay(),
            if (_showSplash)
              CrabFolderSplash(
                onFinished: () {
                  if (!mounted) return;
                  setState(() => _showSplash = false);
                },
              ),
          ],
        );
      },
    );
  }
}
