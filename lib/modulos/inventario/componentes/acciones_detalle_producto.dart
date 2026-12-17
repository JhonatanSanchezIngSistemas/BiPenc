import 'package:flutter/material.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Abre un diálogo a pantalla completa con zoom para la imagen de un producto.
void abrirImagenProductoCompleta(BuildContext context, String? imagePath) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (ctx) => Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(
              child: ImagenRobusta(
                imagePath: imagePath,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        Positioned(
          top: MediaQuery.of(ctx).padding.top + 12,
          right: 12,
          child: IconButton(
            onPressed: () => Navigator.pop(ctx),
            style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.6)),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

/// Barra de acciones inferiores en el detalle de producto según el rol activo.
class AccionesDetalleProducto extends StatelessWidget {
  final bool esAdmin;
  final bool esAlmacen;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;
  final VoidCallback onAgregarVenta;

  const AccionesDetalleProducto({
    super.key,
    required this.esAdmin,
    required this.esAlmacen,
    required this.onEditar,
    required this.onEliminar,
    required this.onAgregarVenta,
  });

  @override
  Widget build(BuildContext context) {
    final estiloPrimario = ElevatedButton.styleFrom(
      backgroundColor: TokensColor.primario,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 13),
    );
    if (!esAdmin && !esAlmacen) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onAgregarVenta,
          icon: const Icon(Icons.add_shopping_cart),
          label: const Text('Agregar a venta'),
          style: estiloPrimario,
        ),
      );
    }
    if (esAlmacen) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onEditar,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Editar producto'),
          style: estiloPrimario,
        ),
      );
    }
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: onEditar,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar'),
                style: estiloPrimario,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onAgregarVenta,
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('A venta'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: TokensColor.textoPrimario,
                  side: const BorderSide(color: TokensColor.borde),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: onEliminar,
            icon: const Icon(Icons.delete_outline,
                color: TokensColor.error, size: 18),
            label: const Text('Eliminar producto',
                style: TextStyle(color: TokensColor.error)),
          ),
        ),
      ],
    );
  }
}
