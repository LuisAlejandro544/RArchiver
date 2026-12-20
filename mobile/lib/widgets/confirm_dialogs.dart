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
  final result = await showDialog<String>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => _TextInputDialog(
      title: title,
      hintText: hintText,
      initialValue: initialValue,
      confirmLabel: confirmLabel,
      obscureText: obscureText,
    ),
  );
  return (result != null && result.isNotEmpty) ? result : null;
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.hintText,
    required this.initialValue,
    required this.confirmLabel,
    required this.obscureText,
  });

  final String title;
  final String hintText;
  final String initialValue;
  final String confirmLabel;
  final bool obscureText;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: widget.obscureText,
        decoration: InputDecoration(hintText: widget.hintText),
        onSubmitted: (val) => Navigator.of(context).pop(val.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppPalette.rustPrimary),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required int itemCount,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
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

Future<bool> showOverwriteConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppPalette.rustPrimary),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Sobrescribir'),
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
  final sizeText = entry.isDir
      ? formatItemCount(entry.itemCount?.toInt())
      : formatBytes(entry.sizeBytes.toInt());

  await showDialog<void>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      title: Text(entry.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PropLine('Tipo', categoryLabel(entry.category)),
          _PropLine('Ruta', entry.path),
          _PropLine('Tamaño', sizeText),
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
