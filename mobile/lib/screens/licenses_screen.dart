/// Pantalla dedicada de documentación de librerías, dependencias y licencias.
///
/// Accesible desde Ajustes, permite buscar y filtrar todas las dependencias
/// directas de Rust (`/rust/Cargo.toml`), Flutter (`/mobile/pubspec.yaml`) y
/// el aviso oficial de RARLAB UnRAR para descompresión `.rar`. Al tocar una
/// librería abre una hoja inferior (`useRootNavigator: true`) con el texto
/// legal completo y botón para copiarlo.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rarchiver/core/models/dependency_licenses.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

enum _LicenseFilter { all, rust, flutter, rar, dev }

class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  final TextEditingController _searchController = TextEditingController();
  _LicenseFilter _filter = _LicenseFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DependencyLicense> get _filteredDependencies {
    final needle = _query.trim().toLowerCase();
    return kProjectDependencies.where((dep) {
      final matchesFilter = switch (_filter) {
        _LicenseFilter.all => true,
        _LicenseFilter.rust => dep.ecosystem == DependencyEcosystem.rust,
        _LicenseFilter.flutter => dep.ecosystem == DependencyEcosystem.flutter,
        _LicenseFilter.rar => dep.ecosystem == DependencyEcosystem.rar,
        _LicenseFilter.dev => dep.isDev,
      };
      if (!matchesFilter) return false;
      if (needle.isEmpty) return true;
      return dep.name.toLowerCase().contains(needle) ||
          dep.licenseLabel.toLowerCase().contains(needle) ||
          dep.purpose.toLowerCase().contains(needle) ||
          dep.version.toLowerCase().contains(needle);
    }).toList();
  }

  void _openLicenseSheet(DependencyLicense dep) {
    final combinedText = dep.licenseIds
        .map((id) => '=== ${licenseTextTitle(id)} ===\n\n${licenseFullText(id).trim()}')
        .join('\n\n\n');

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final accent = _ecosystemColor(dep.ecosystem);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Icon(
                          _ecosystemIcon(dep.ecosystem),
                          color: accent,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dep.name,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${_ecosystemLabel(dep.ecosystem)} · v${dep.version} · ${dep.licenseLabel}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    dep.purpose,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                      child: SingleChildScrollView(
                        controller: scrollController,
                        child: SelectableText(
                          combinedText,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.8,
                            height: 1.48,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppPalette.rustPrimary,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: combinedText));
                        if (!sheetContext.mounted) return;
                        Navigator.of(sheetContext).pop();
                        if (!mounted) return;
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text('Licencia de ${dep.name} copiada'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copiar texto de licencia'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openRarNoticeSheet() {
    final rarDep = kProjectDependencies.firstWhere(
      (d) => d.ecosystem == DependencyEcosystem.rar,
    );
    _openLicenseSheet(rarDep);
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredDependencies;
    final rustCount = kProjectDependencies
        .where((d) =>
            d.ecosystem == DependencyEcosystem.rust ||
            d.ecosystem == DependencyEcosystem.rar)
        .length;
    final flutterCount = kProjectDependencies
        .where((d) => d.ecosystem == DependencyEcosystem.flutter)
        .length;
    final engine = RustService.getEngineInfo();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Librerías y licencias'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        children: [
          _SummaryHeaderCard(
            total: kProjectDependencies.length,
            rustCount: rustCount,
            flutterCount: flutterCount,
          ),
          const SizedBox(height: 12),
          _RarNoticeCard(onTap: _openRarNoticeSheet),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            onChanged: (val) => setState(() => _query = val),
            decoration: InputDecoration(
              hintText: 'Buscar librería, licencia o función...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip(_LicenseFilter.all, 'Todas (${kProjectDependencies.length})'),
                const SizedBox(width: 8),
                _buildFilterChip(_LicenseFilter.rust, 'Rust'),
                const SizedBox(width: 8),
                _buildFilterChip(_LicenseFilter.flutter, 'Flutter / Dart'),
                const SizedBox(width: 8),
                _buildFilterChip(_LicenseFilter.rar, 'RAR / UnRAR'),
                const SizedBox(width: 8),
                _buildFilterChip(_LicenseFilter.dev, 'Solo dev'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (items.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.search_off_rounded,
                      size: 40,
                      color: AppPalette.rustBright,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'No hay dependencias que coincidan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Prueba con otro nombre o cambia el filtro superior.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            for (final dep in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DependencyCard(
                  dep: dep,
                  onTap: () => _openLicenseSheet(dep),
                ),
              ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.menu_book_rounded,
                color: AppPalette.tealAccent,
              ),
              title: const Text('Avisos transitivos de Flutter / SDK'),
              subtitle: const Text(
                'Abre el registro automático generado por Flutter para paquetes secundarios',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showLicensePage(
                context: context,
                applicationName: engine.appName,
                applicationVersion: engine.coreVersion,
                applicationLegalese:
                    'RArchiver · Motor nativo Rust + interfaz Flutter.\n'
                    'Sin licencias copyleft (GPL/LGPL/AGPL).\n'
                    'Soporte .rar de solo descompresión bajo licencia oficial RARLAB UnRAR.',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(_LicenseFilter value, String label) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppPalette.rustPrimary.withValues(alpha: 0.24),
      side: BorderSide(
        color: selected
            ? AppPalette.rustPrimary
            : Theme.of(context).dividerColor,
      ),
      labelStyle: TextStyle(
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? AppPalette.rustBright : null,
      ),
      onSelected: (_) => setState(() => _filter = value),
    );
  }
}

class _SummaryHeaderCard extends StatelessWidget {
  const _SummaryHeaderCard({
    required this.total,
    required this.rustCount,
    required this.flutterCount,
  });

  final int total;
  final int rustCount;
  final int flutterCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppPalette.rustPrimary.withValues(alpha: 0.22),
            AppPalette.darkCard,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppPalette.rustPrimary.withValues(alpha: 0.42),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.verified_user_rounded,
                color: AppPalette.rustBright,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Documentación de dependencias',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Todas las librerías directas usadas por RArchiver. '
            'Sin dependencias GPL, LGPL ni AGPL.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Total',
                  value: '$total',
                  color: AppPalette.rustBright,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  label: 'Rust',
                  value: '$rustCount',
                  color: AppPalette.archive,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  label: 'Flutter',
                  value: '$flutterCount',
                  color: AppPalette.tealAccent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _RarNoticeCard extends StatelessWidget {
  const _RarNoticeCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF1F1612),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppPalette.archive.withValues(alpha: 0.48)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppPalette.archive.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.gavel_rounded,
                  color: AppPalette.archive,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Aviso legal obligatorio · RARLAB UnRAR',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.8,
                        color: Color(0xFFFDE68A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      kRarLicenseSummary,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.38,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Toca para leer el texto oficial completo',
                      style: TextStyle(
                        fontSize: 11.8,
                        fontWeight: FontWeight.w700,
                        color: AppPalette.archive,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DependencyCard extends StatelessWidget {
  const _DependencyCard({
    required this.dep,
    required this.onTap,
  });

  final DependencyLicense dep;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = _ecosystemColor(dep.ecosystem);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: accent.withValues(alpha: 0.34)),
                ),
                child: Icon(
                  _ecosystemIcon(dep.ecosystem),
                  color: accent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            dep.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        Text(
                          'v${dep.version}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      dep.purpose,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _TagBadge(
                          text: _ecosystemLabel(dep.ecosystem),
                          color: accent,
                        ),
                        _TagBadge(
                          text: dep.licenseLabel,
                          color: AppPalette.document,
                        ),
                        if (dep.isDev)
                          const _TagBadge(
                            text: 'Dev / CI',
                            color: AppPalette.code,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Icon(Icons.chevron_right_rounded, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagBadge extends StatelessWidget {
  const _TagBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.36)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

Color _ecosystemColor(DependencyEcosystem ecosystem) {
  return switch (ecosystem) {
    DependencyEcosystem.rust => AppPalette.rustBright,
    DependencyEcosystem.flutter => AppPalette.tealAccent,
    DependencyEcosystem.rar => AppPalette.archive,
  };
}

IconData _ecosystemIcon(DependencyEcosystem ecosystem) {
  return switch (ecosystem) {
    DependencyEcosystem.rust => Icons.memory_rounded,
    DependencyEcosystem.flutter => Icons.phone_android_rounded,
    DependencyEcosystem.rar => Icons.folder_zip_rounded,
  };
}

String _ecosystemLabel(DependencyEcosystem ecosystem) {
  return switch (ecosystem) {
    DependencyEcosystem.rust => 'Rust',
    DependencyEcosystem.flutter => 'Flutter / Dart',
    DependencyEcosystem.rar => 'RAR · Solo lectura',
  };
}
