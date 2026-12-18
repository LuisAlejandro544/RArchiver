/// Pantalla de accesos rápidos y carpetas favoritas del usuario.
///
/// Facilita saltar con un toque a Descargas, Imágenes, Videos, Documentos,
/// Música y cualquier carpeta anclada desde el explorador.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:rarchiver/core/services/storage_paths.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/state/explorer_provider.dart';
import 'package:rarchiver/state/settings_provider.dart';

class BookmarksScreen extends ConsumerWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);

    void openPath(String path) {
      ref.read(explorerProvider.notifier).navigateTo(path);
      context.go('/explorer');
    }

    final shortcuts = [
      ('Memoria interna', StoragePaths.internalRoot, Icons.smartphone_rounded, AppPalette.rustPrimary),
      ('Descargas', StoragePaths.downloads, Icons.download_rounded, AppPalette.tealAccent),
      ('Documentos', StoragePaths.documents, Icons.description_rounded, AppPalette.document),
      ('Imágenes', StoragePaths.pictures, Icons.image_rounded, AppPalette.image),
      ('Cámara (DCIM)', StoragePaths.dcim, Icons.camera_alt_rounded, AppPalette.folder),
      ('Música', StoragePaths.music, Icons.music_note_rounded, AppPalette.audio),
      ('Videos', StoragePaths.movies, Icons.movie_rounded, AppPalette.video),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accesos y favoritos'),
        actions: [
          IconButton(
            tooltip: 'Ajustes',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text(
            'Carpetas del dispositivo',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: shortcuts.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.15,
            ),
            itemBuilder: (context, idx) {
              final item = shortcuts[idx];
              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => openPath(item.$2),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: item.$4.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(item.$3, color: item.$4),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.$1,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          const Text(
            'Tus favoritos anclados',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (settings.bookmarks.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('Aún no has guardado carpetas favoritas.'),
              ),
            )
          else
            for (final path in settings.bookmarks)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: const Icon(Icons.bookmark_rounded, color: AppPalette.rustBright),
                  title: Text(p.basename(path).isEmpty ? path : p.basename(path)),
                  subtitle: Text(path, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    tooltip: 'Quitar favorito',
                    onPressed: () => settingsNotifier.toggleBookmark(path),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  onTap: () => openPath(path),
                ),
              ),
        ],
      ),
    );
  }
}
