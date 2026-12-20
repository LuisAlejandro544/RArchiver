/// Popup inferior contextual con acciones rápidas para archivos y carpetas.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

class QuickActionSheet extends StatelessWidget {
  const QuickActionSheet({
    super.key,
    required this.entry,
    required this.isBookmarked,
    required this.onOpen,
    required this.onViewAsText,
    this.onViewImage,
    this.onPlayAudio,
    this.onPlayVideo,
    this.onViewMarkdown,
    this.onInspectApk,
    required this.onInspectArchive,
    required this.onCompress,
    required this.onHash,
    required this.onCopy,
    required this.onMove,
    required this.onRename,
    required this.onShare,
    required this.onBookmark,
    required this.onProperties,
    required this.onDelete,
  });

  final rust.FileEntry entry;
  final bool isBookmarked;
  final VoidCallback onOpen;
  final VoidCallback onViewAsText;
  final VoidCallback? onViewImage;
  final VoidCallback? onPlayAudio;
  final VoidCallback? onPlayVideo;
  final VoidCallback? onViewMarkdown;
  final VoidCallback? onInspectApk;
  final VoidCallback onInspectArchive;
  final VoidCallback onCompress;
  final VoidCallback onHash;
  final VoidCallback onCopy;
  final VoidCallback onMove;
  final VoidCallback onRename;
  final VoidCallback onShare;
  final VoidCallback onBookmark;
  final VoidCallback onProperties;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(entry.category);
    final isArchive = !entry.isDir && isArchiveFileName(entry.name);
    final isApk = !entry.isDir && isApkFileName(entry.name);
    final isImage = !entry.isDir && isImageFileName(entry.name);
    final isAudio = !entry.isDir && isAudioFileName(entry.name);
    final isVideo = !entry.isDir && isVideoFileName(entry.name);
    final isMarkdown = !entry.isDir && isMarkdownFileName(entry.name);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(categoryIcon(entry.category), color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        entry.isDir
                            ? formatItemCount(entry.itemCount?.toInt())
                            : formatBytes(entry.sizeBytes.toInt()),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(),
            if (isApk && onInspectApk != null)
              _ActionRow(
                icon: Icons.android_rounded,
                label: 'Inspeccionar APK (info, ABI y permisos)',
                color: AppPalette.apk,
                onTap: onInspectApk!,
              ),
            if (isArchive)
              _ActionRow(
                icon: Icons.unarchive_rounded,
                label: 'Ver contenido / Extraer',
                color: AppPalette.rustBright,
                onTap: onInspectArchive,
              ),
            if (isImage && onViewImage != null)
              _ActionRow(
                icon: Icons.image_rounded,
                label: 'Ver imagen (visor nativo)',
                color: AppPalette.image,
                onTap: onViewImage!,
              ),
            if (isAudio && onPlayAudio != null)
              _ActionRow(
                icon: Icons.audiotrack_rounded,
                label: 'Reproducir audio (reproductor nativo)',
                color: AppPalette.audio,
                onTap: onPlayAudio!,
              ),
            if (isVideo && onPlayVideo != null)
              _ActionRow(
                icon: Icons.movie_rounded,
                label: 'Reproducir video (visor nativo)',
                color: AppPalette.video,
                onTap: onPlayVideo!,
              ),
            if (isMarkdown && onViewMarkdown != null)
              _ActionRow(
                icon: Icons.article_rounded,
                label: 'Ver Markdown renderizado',
                color: AppPalette.document,
                onTap: onViewMarkdown!,
              ),
            if (!entry.isDir)
              _ActionRow(
                icon: Icons.article_outlined,
                label: 'Ver como texto (visor nativo)',
                color: AppPalette.code,
                onTap: onViewAsText,
              ),
            _ActionRow(
              icon: entry.isDir ? Icons.folder_open_rounded : Icons.open_in_new_rounded,
              label: entry.isDir ? 'Abrir carpeta' : 'Abrir con app externa',
              onTap: onOpen,
            ),
            _ActionRow(
              icon: Icons.archive_rounded,
              label: 'Comprimir en archivo...',
              color: AppPalette.rustBright,
              onTap: onCompress,
            ),
            if (!entry.isDir)
              _ActionRow(
                icon: Icons.fingerprint_rounded,
                label: 'Verificar hashes (CRC32/MD5/SHA-256/BLAKE3)',
                color: AppPalette.tealAccent,
                onTap: onHash,
              ),
            _ActionRow(icon: Icons.copy_rounded, label: 'Copiar', onTap: onCopy),
            _ActionRow(icon: Icons.drive_file_move_rounded, label: 'Mover', onTap: onMove),
            _ActionRow(icon: Icons.edit_rounded, label: 'Renombrar', onTap: onRename),
            if (entry.isDir)
              _ActionRow(
                icon: isBookmarked ? Icons.bookmark_remove_rounded : Icons.bookmark_add_rounded,
                label: isBookmarked ? 'Quitar de favoritos' : 'Añadir a favoritos',
                onTap: onBookmark,
              ),
            if (!entry.isDir)
              _ActionRow(icon: Icons.share_rounded, label: 'Compartir', onTap: onShare),
            _ActionRow(icon: Icons.info_outline_rounded, label: 'Propiedades', onTap: onProperties),
            _ActionRow(
              icon: Icons.delete_outline_rounded,
              label: 'Eliminar',
              color: Colors.redAccent,
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: Icon(icon, color: color),
      title: Text(
        label,
        style: TextStyle(fontWeight: FontWeight.w600, color: color),
      ),
      onTap: () {
        Navigator.of(context).pop();
        WidgetsBinding.instance.addPostFrameCallback((_) => onTap());
      },
    );
  }
}
