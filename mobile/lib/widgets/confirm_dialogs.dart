/// Popups y diálogos reutilizables para operaciones puntuales de RArchiver.
library;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;

Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String hintText,
  String initialValue = '',
  String confirmLabel = 'Guardar',
  bool obscureText = false,
}) async {
  final controller = TextEditingController(text: initialValue);
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        obscureText: obscureText,
        decoration: InputDecoration(hintText: hintText),
        onSubmitted: (val) => Navigator.of(ctx).pop(val.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppPalette.rustPrimary),
          onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  controller.dispose();
  return (result != null && result.isNotEmpty) ? result : null;
}

Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required int itemCount,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Confirmar eliminación'),
      content: Text(
        'Se eliminará de forma permanente $itemCount elemento(s). Esta acción no se puede deshacer.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

Future<void> showFilePropertiesDialog(
  BuildContext context,
  rust.FileEntry entry,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(entry.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PropLine('Tipo', categoryLabel(entry.category)),
          _PropLine('Ruta', entry.path),
          _PropLine(
            'Tamaño',
            entry.isDir
                ? '${entry.itemCount ?? 0} elementos'
                : formatBytes(entry.sizeBytes.toInt()),
          ),
          _PropLine('Modificado', formatUnixDate(entry.modifiedUnixSecs)),
          _PropLine('Solo lectura', entry.isReadonly ? 'Sí' : 'No'),
          _PropLine('Oculto', entry.isHidden ? 'Sí' : 'No'),
          _PropLine('Enlace simbólico', entry.isSymlink ? 'Sí' : 'No'),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

class _PropLine extends StatelessWidget {
  const _PropLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium,
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}
