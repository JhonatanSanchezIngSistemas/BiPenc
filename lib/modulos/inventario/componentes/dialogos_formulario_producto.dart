import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Muestra selector inferior para elegir cámara o galería.
void mostrarSelectorFuenteFoto(
  BuildContext context, {
  required VoidCallback onCamara,
  required VoidCallback onGaleria,
}) {
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return SafeArea(
        child: Wrap(
          children: [
            ListTile(
              minTileHeight: 52,
              leading: Icon(Icons.camera_alt, color: cs.primary),
              title: const Text('Tomar foto con cámara'),
              onTap: () {
                Navigator.pop(ctx);
                onCamara();
              },
            ),
            ListTile(
              minTileHeight: 52,
              leading: Icon(Icons.photo_library, color: cs.primary),
              title: const Text('Seleccionar de galería / archivos'),
              onTap: () {
                Navigator.pop(ctx);
                onGaleria();
              },
            ),
          ],
        ),
      );
    },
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
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          const Icon(Icons.warning, color: TokensColor.advertencia),
          const SizedBox(width: 8),
          Text('SKU Duplicado', style: TextStyle(color: cs.onSurface)),
        ]),
        content: Text(
          'El código "$sku" ya existe en el sistema (ID: $existingId).\n\n'
          '¿Deseas editar el producto existente o usar otro código?',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              foregroundColor: cs.onSurfaceVariant,
            ),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Usar otro código'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: TokensColor.advertencia,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.edit, size: 16),
            label: const Text('Editar existente'),
          ),
        ],
      );
    },
  );
  return res == true;
}

/// Diálogo para añadir una nueva categoría al catálogo.
Future<String?> mostrarDialogoNuevaCategoria(BuildContext context) async {
  final ctrl = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Nueva Categoría', style: TextStyle(color: cs.onSurface)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: TextStyle(color: cs.onSurface),
          decoration: InputDecoration(
            hintText: 'Ej: Termos, Regalos...',
            hintStyle:
                TextStyle(color: cs.onSurfaceVariant.withValues(alpha: 0.7)),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CANCELAR'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('AÑADIR'),
          ),
        ],
      );
    },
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
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title:
            Text('Eliminar categoría', style: TextStyle(color: cs.onSurface)),
        content: Text(
          'Se intentará eliminar "$categoria" si no tiene productos asociados.',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.error,
              foregroundColor: cs.onError,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      );
    },
  );
  return res == true;
}
