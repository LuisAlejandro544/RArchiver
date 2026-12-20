/// Sección de permisos declarados en el manifiesto de un archivo `.apk`.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

class ApkPermissionsSection extends StatefulWidget {
  const ApkPermissionsSection({
    super.key,
    required this.permissions,
  });

  final List<String> permissions;

  @override
  State<ApkPermissionsSection> createState() => _ApkPermissionsSectionState();
}

class _ApkPermissionsSectionState extends State<ApkPermissionsSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final perms = widget.permissions;
    final visibleCount = _expanded ? perms.length : perms.length.clamp(0, 8);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 18,
                  color: AppPalette.folder,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Permisos solicitados (${perms.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (perms.isEmpty)
              Text(
                'Este paquete no declara permisos explícitos.',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else ...[
              for (var i = 0; i < visibleCount; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 5),
                        child: Icon(
                          Icons.circle,
                          size: 6,
                          color: AppPalette.rustBright,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          perms[i].replaceFirst('android.permission.', ''),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (perms.length > 8)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded
                          ? 'Mostrar menos'
                          : 'Ver los ${perms.length - 8} permisos restantes',
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
