/// Pantalla de ajustes generales y detalles técnicos del motor Rust.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rarchiver/core/models/dependency_licenses.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/permission_service.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:rarchiver/state/settings_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final engine = RustService.getEngineInfo();

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const _SectionHeader('Apariencia'),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_rounded),
                        label: Text('Oscuro'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_rounded),
                        label: Text('Claro'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded),
                        label: Text('Sistema'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (selection) =>
                        notifier.setThemeMode(selection.first),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  value: settings.showSplashAnimation,
                  activeThumbColor: AppPalette.rustPrimary,
                  secondary: const Icon(
                    Icons.animation_rounded,
                    color: AppPalette.rustBright,
                  ),
                  title: const Text('Animación de entrada'),
                  subtitle: const Text(
                    'Muestra el cangrejo entrando en la carpeta al abrir la app',
                  ),
                  onChanged: notifier.setShowSplashAnimation,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionHeader('Explorador'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: settings.showHidden,
                  activeThumbColor: AppPalette.rustPrimary,
                  title: const Text('Mostrar archivos ocultos'),
                  subtitle: const Text('Incluye elementos que empiezan con punto (.)'),
                  onChanged: notifier.setShowHidden,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  value: settings.foldersFirst,
                  activeThumbColor: AppPalette.rustPrimary,
                  title: const Text('Carpetas siempre arriba'),
                  onChanged: notifier.setFoldersFirst,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionHeader('Compresión predeterminada'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<rust.ArchiveFormat>(
                    initialValue: settings.defaultFormat == rust.ArchiveFormat.rar
                        ? rust.ArchiveFormat.zip
                        : settings.defaultFormat,
                    decoration: const InputDecoration(
                      labelText: 'Formato preferido',
                    ),
                    items: compressibleArchiveFormats
                        .map(
                          (f) => DropdownMenuItem(
                            value: f,
                            child: Text(formatDisplayName(f)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) notifier.setDefaultFormat(val);
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Nivel predeterminado'),
                      Chip(label: Text('${settings.defaultCompressionLevel} / 9')),
                    ],
                  ),
                  Slider(
                    value: settings.defaultCompressionLevel.toDouble(),
                    min: 0,
                    max: 9,
                    divisions: 9,
                    activeColor: AppPalette.rustPrimary,
                    onChanged: (val) => notifier.setDefaultCompressionLevel(val.round()),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionHeader('Permisos Android'),
          const Card(
            child: ListTile(
              leading: Icon(Icons.admin_panel_settings_rounded,
                  color: AppPalette.tealAccent),
              title: Text('Acceso a todo el almacenamiento'),
              subtitle: Text('Configuración para APK directo (Android 11+)'),
              trailing: Icon(Icons.chevron_right_rounded),
              onTap: PermissionService.openSystemSettings,
            ),
          ),
          const SizedBox(height: 16),
          const _SectionHeader('Herramientas de desarrollo'),
          Card(
            child: SwitchListTile(
              value: settings.showDebugMonitor,
              activeThumbColor: AppPalette.rustPrimary,
              secondary: const Icon(
                Icons.speed_rounded,
                color: AppPalette.rustBright,
              ),
              title: const Text('Burbuja de rendimiento (Debug)'),
              subtitle: const Text(
                'Muestra FPS, latencia y memoria de Rust, RAM de la app y RAM libre/total del teléfono',
              ),
              onChanged: notifier.setShowDebugMonitor,
            ),
          ),
          const SizedBox(height: 16),
          const _SectionHeader('Motor nativo'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${engine.appName} Core v${engine.coreVersion}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text('Arquitectura activa: ${engine.rustTargetArch}'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: engine.supportedFormats
                        .map((fmt) => Chip(label: Text(fmt)))
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionHeader('Información legal y dependencias'),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.menu_book_rounded,
                color: AppPalette.rustBright,
              ),
              title: const Text('Librerías y licencias'),
              subtitle: Text(
                '${kProjectDependencies.length} dependencias documentadas (incluye aviso RARLAB UnRAR)',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push('/licenses'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    );
  }
}
