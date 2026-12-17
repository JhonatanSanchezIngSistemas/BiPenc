import 'package:flutter/material.dart';

/// Muestra selector inferior para elegir cámara o galería.
void mostrarSelectorFuenteFoto(
  BuildContext context, {
  required VoidCallback onCamara,
  required VoidCallback onGaleria,
}) {
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt, color: Colors.teal),
            title: const Text('Tomar foto con cámara'),
            onTap: () {
              Navigator.pop(ctx);
              onCamara();
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library, color: Colors.teal),
            title: const Text('Seleccionar de galería / archivos'),
            onTap: () {
              Navigator.pop(ctx);
              onGaleria();
            },
          ),
        ],
      ),
    ),
  );
}

/// Diálogo cuando se detecta un SKU duplicado al crear un producto nuevo.
Future<bool> mostrarDialogoSkuDuplicado(
  BuildContext context, {
  required String sku,
  required String? existingId,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.grey.shade900,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(children: [
        Icon(Icons.warning, color: Colors.amber),
        SizedBox(width: 8),
        Text('SKU Duplicado', style: TextStyle(color: Colors.white)),
      ]),
      content: Text(
        'El código "$sku" ya existe en el sistema (ID: $existingId).\n\n'
        '¿Deseas editar el producto existente o usar otro código?',
        style: const TextStyle(color: Colors.white70),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Usar otro código',
              style: TextStyle(color: Colors.white54)),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Colors.orange),
          onPressed: () => Navigator.pop(ctx, true),
          icon: const Icon(Icons.edit, size: 16),
          label: const Text('Editar existente'),
        ),
      ],
    ),
  );
  return res == true;
}

/// Diálogo para añadir una nueva categoría al catálogo.
Future<String?> mostrarDialogoNuevaCategoria(BuildContext context) async {
  final ctrl = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.grey.shade900,
      title:
          const Text('Nueva Categoría', style: TextStyle(color: Colors.white)),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(
          hintText: 'Ej: Termos, Regalos...',
          hintStyle: TextStyle(color: Colors.white24),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('CANCELAR'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text('AÑADIR'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

/// Diálogo de confirmación para intentar eliminar una categoría sin uso.
Future<bool> mostrarDialogoEliminarCategoria(
  BuildContext context,
  String categoria,
) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.grey.shade900,
      title: const Text('Eliminar categoría',
          style: TextStyle(color: Colors.white)),
      content: Text(
        'Se intentará eliminar "$categoria" si no tiene productos asociados.',
        style: const TextStyle(color: Colors.white70),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  return res == true;
}
