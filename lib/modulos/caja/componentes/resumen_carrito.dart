import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'fila_item_carrito.dart';

export 'fila_item_carrito.dart';

/// Resumen del carrito en componente reutilizable con soporte claro/oscuro.
class ResumenCarrito extends StatelessWidget {
  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Callback opcional para abrir el escáner.
  final Future<void> Function()? onScanProduct;

  /// Callback para agregar un producto rápido (nombre, cantidad y precio).
  final VoidCallback onAgregarProductoRapido;

  /// Callback para abrir o enfocar la búsqueda de productos.
  final VoidCallback onAbrirBusqueda;

  /// Crea el resumen visual del carrito activo.
  const ResumenCarrito({
    super.key,
    required this.pos,
    this.onScanProduct,
    required this.onAgregarProductoRapido,
    required this.onAbrirBusqueda,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (pos.items.isEmpty) {
      return _buildEstadoVacio(cs);
    }

    return Column(
      children: [
        Expanded(child: _buildGridCarrito()),
        _BarraAgregarRapido(
          onAgregarProductoRapido: onAgregarProductoRapido,
          onAbrirBusqueda: onAbrirBusqueda,
        ),
      ],
    );
  }

  Widget _buildGridCarrito() {
    return LayoutBuilder(
      builder: (_, constraints) {
        final w = constraints.maxWidth;
        final cols = w < 540 ? 2 : (w < 840 ? 3 : 4);
        return GridView.builder(
          padding: const EdgeInsets.all(10),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.72,
          ),
          itemCount: pos.items.length,
          itemBuilder: (_, i) => FilaItemCarrito(
            index: i,
            item: pos.items[i],
            pos: pos,
          ),
        );
      },
    );
  }

  Widget _buildEstadoVacio(ColorScheme cs) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shopping_cart_outlined,
                size: 56, color: cs.onSurfaceVariant),
            const SizedBox(height: 10),
            Text('Carrito vacío',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () {
                RegistroApp.info(
                  'Botón + Producto rápido (carrito vacío)',
                  tag: 'UX_ACCION',
                );
                onAgregarProductoRapido();
              },
              icon: const Icon(Icons.post_add_rounded, size: 20),
              label: const Text('+ Producto rápido'),
              style: FilledButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarraAgregarRapido extends StatelessWidget {
  final VoidCallback onAgregarProductoRapido;
  final VoidCallback onAbrirBusqueda;

  const _BarraAgregarRapido({
    required this.onAgregarProductoRapido,
    required this.onAbrirBusqueda,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () {
                RegistroApp.info(
                  'Botón + Producto rápido (barra carrito)',
                  tag: 'UX_ACCION',
                );
                onAgregarProductoRapido();
              },
              icon: const Icon(Icons.post_add_rounded, size: 18),
              label: const Text(
                '+ Producto rápido',
                overflow: TextOverflow.ellipsis,
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                backgroundColor: cs.primaryContainer,
                foregroundColor: cs.onPrimaryContainer,
                side: BorderSide(color: cs.primary.withValues(alpha: 0.45)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: () {
              RegistroApp.info(
                'Botón Buscar (barra carrito)',
                tag: 'UX_ACCION',
              );
              onAbrirBusqueda();
            },
            icon: const Icon(Icons.search, size: 18),
            label: const Text('Buscar'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
              foregroundColor: cs.onSurface,
              side: BorderSide(color: cs.outline),
            ),
          ),
        ],
      ),
    );
  }
}
