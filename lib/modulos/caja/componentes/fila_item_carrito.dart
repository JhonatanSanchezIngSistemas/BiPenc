import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'dialogo_editar_generico.dart';
import 'hoja_opciones_item_carrito.dart';

/// Tarjeta de un ítem dentro del carrito de compras.
class FilaItemCarrito extends StatelessWidget {
  /// Índice del ítem en el carrito.
  final int index;

  /// Datos del ítem.
  final ItemCarrito item;

  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Crea la tarjeta visual para un ítem del carrito.
  const FilaItemCarrito({
    super.key,
    required this.index,
    required this.item,
    required this.pos,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.surface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _buildImagenConCerrar(context, cs)),
          _buildInfoYControles(context, cs),
        ],
      ),
    );
  }

  Widget _buildImagenConCerrar(BuildContext context, ColorScheme cs) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: () => _alTocarItem(context),
          onLongPress: () => _alTocarItem(context),
          child: Container(
            color: cs.surfaceContainerHighest,
            child: ImagenRobusta(
              imagePath: item.producto.imagenPath,
              width: 240,
              fit: BoxFit.cover,
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: InkWell(
            onTap: () => pos.eliminarItem(index),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: 0.65),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close, size: 14, color: cs.surface),
            ),
          ),
        ),
      ],
    );
  }

  void _alTocarItem(BuildContext context) {
    RegistroApp.info(
      'Tap ítem carrito (${item.producto.nombre})',
      tag: 'UX_ACCION',
    );
    if (item.producto.id.startsWith('GEN-')) {
      showDialogoEditarGenerico(context, index: index, item: item, pos: pos);
      return;
    }
    showHojaOpcionesItemCarrito(context, pos: pos, index: index, item: item);
  }

  Widget _buildInfoYControles(BuildContext context, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.producto.nombre,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          _buildPrecios(context, cs),
          const SizedBox(height: 4),
          _buildControlesCantidad(context, cs),
        ],
      ),
    );
  }

  Widget _buildPrecios(BuildContext context, ColorScheme cs) {
    return GestureDetector(
      onLongPress: () =>
          showDialogoPrecioItem(context, pos: pos, index: index, item: item),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'S/.${item.subtotal.toStringAsFixed(2)}',
            style: TextStyle(
              color: cs.primary,
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            '@${item.precioActual.toStringAsFixed(2)}',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 10.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlesCantidad(BuildContext context, ColorScheme cs) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          iconSize: 24,
          color: cs.onSurfaceVariant,
          onPressed: () => pos.actualizarCantidad(index, -1),
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Tooltip(
          message: 'Tocar para editar cantidad',
          child: InkWell(
            onTap: () => showDialogoCantidadItem(
              context,
              pos: pos,
              index: index,
              item: item,
            ),
            borderRadius: BorderRadius.circular(8),
            child: _buildBadgeCantidad(cs),
          ),
        ),
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          iconSize: 24,
          color: cs.primary,
          onPressed: () => pos.actualizarCantidad(index, 1),
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }

  Widget _buildBadgeCantidad(ColorScheme cs) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Text(
          '${item.cantidad}',
          style: TextStyle(
            color: cs.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: 14,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
