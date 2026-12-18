/// Punto de entrada de RArchiver en Flutter.
///
/// Inicializa primero el núcleo nativo en Rust (`librarchiver_core.so`) y luego
/// arranca la aplicación envuelta en `ProviderScope` con temas claro/oscuro.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rarchiver/core/router/app_router.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/state/settings_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustService.ensureInitialized();
  runApp(const ProviderScope(child: RArchiverApp()));
}

class RArchiverApp extends ConsumerWidget {
  const RArchiverApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final settings = ref.watch(settingsProvider);

    return MaterialApp.router(
      title: 'RArchiver',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      routerConfig: router,
    );
  }
}
