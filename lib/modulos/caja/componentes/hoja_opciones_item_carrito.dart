import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/modales/modal_detalle_producto.dart';
import 'dialogos_item_carrito.dart';
import 'hoja_vincular_codigo.dart';

export 'dialogos_item_carrito.dart';

/// Abre la hoja de opciones rápidas para un ítem existente del carrito.
void showHojaOpcionesItemCarrito(
  BuildContext context, {
  required ProveedorCaja pos,
  required int index,
  required ItemCarrito item,
}) {
  final cs = Theme.of(context).colorScheme;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: cs.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _HojaOpcionesItem(
      parentCtx: context,
      sheetCtx: ctx,
      cs: cs,
      pos: pos,
      index: index,
      item: item,
    ),
  );
}

class _HojaOpcionesItem extends StatelessWidget {
  final BuildContext parentCtx;
  final BuildContext sheetCtx;
  final ColorScheme cs;
  final ProveedorCaja pos;
  final int index;
  final ItemCarrito item;

  const _HojaOpcionesItem({
    required this.parentCtx,
    required this.sheetCtx,
    required this.cs,
    required this.pos,
    required this.index,
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHandle(),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                item.producto.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: cs.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(height: 6),
            _buildOpcionEditarPrecio(),
            _buildOpcionEditarCantidad(),
            _buildOpcionVincularCodigo(),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.pop(sheetCtx),
              style: OutlinedButton.styleFrom(
                foregroundColor: cs.onSurfaceVariant,
                side: BorderSide(color: cs.outline),
              ),
              child: const Text('Cerrar / Volver'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: cs.outline,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  Widget _buildOpcionEditarPrecio() {
    return ListTile(
      leading: Icon(Icons.sell_outlined, color: cs.onSurfaceVariant),
      title: Text('Editar precio', style: TextStyle(color: cs.onSurface)),
      subtitle: Text(
        'Actual: S/. ${item.precioActual.toStringAsFixed(2)}',
        style: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 11,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      onTap: () {
        Navigator.pop(sheetCtx);
        showModalBottomSheet<void>(
          context: parentCtx,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => ModalDetalleProducto(
            producto: item.producto,
            onApplyManualPrice: (precio) => pos.setPrecioManual(index, precio),
          ),
        );
      },
    );
  }

  Widget _buildOpcionEditarCantidad() {
    return ListTile(
      leading:
          Icon(Icons.format_list_numbered_rounded, color: cs.onSurfaceVariant),
      title: Text('Editar cantidad', style: TextStyle(color: cs.onSurface)),
      subtitle: Text(
        'Actual: ${item.cantidad}',
        style: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 11,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      onTap: () {
        Navigator.pop(sheetCtx);
        showDialogoCantidadItem(parentCtx, pos: pos, index: index, item: item);
      },
    );
  }

  Widget _buildOpcionVincularCodigo() {
    return ListTile(
      leading: Icon(Icons.swap_horiz_rounded, color: cs.primary),
      title: Text('Corregir vínculo de código', style: TextStyle(color: cs.primary)),
      subtitle: Text(
        'El código escaneado era de otro producto',
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
      ),
      onTap: () async {
        Navigator.pop(sheetCtx);
        final codigo = item.producto.presentaciones.isNotEmpty
            ? (item.producto.presentaciones.first.barcode ?? item.producto.skuCode)
            : item.producto.skuCode;
        await showHojaVincularCodigo(
          parentCtx,
          pos: pos,
          codigoBarras: codigo,
          productoAntiguo: item.producto,
        );
      },
    );
  }
}
