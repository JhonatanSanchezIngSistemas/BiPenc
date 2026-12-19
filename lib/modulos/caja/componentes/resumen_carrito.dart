import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/ui/modales/modal_detalle_producto.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'hoja_vincular_codigo.dart';

/// Resumen del carrito en componente reutilizable con soporte claro/oscuro.
class ResumenCarrito extends StatelessWidget {
  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Callback para abrir el escáner cuando el carrito está vacío.
  final Future<void> Function() onScanProduct;

  /// Constructor estándar.
  const ResumenCarrito({
    super.key,
    required this.pos,
    required this.onScanProduct,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (pos.items.isEmpty) {
      return _buildEstadoVacio(cs);
    }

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
          itemBuilder: (ctx, i) => FilaItemCarrito(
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
              onPressed: onScanProduct,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('ESCANEAR PRODUCTO'),
              style: FilledButton.styleFrom(
                backgroundColor: cs.primaryContainer,
                foregroundColor: cs.onPrimaryContainer,
                side: BorderSide(color: cs.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de un ítem dentro del carrito de compras.
class FilaItemCarrito extends StatelessWidget {
  /// Índice del ítem en el carrito.
  final int index;

  /// Datos del ítem.
  final ItemCarrito item;

  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Constructor estándar.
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
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => ModalDetalleProducto(producto: item.producto),
          ),
          onLongPress: () => _editarItemCompleto(context),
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
          GestureDetector(
            onLongPress: () => _editarPrecio(context),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'S/.${item.subtotal.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  '@${item.precioActual.toStringAsFixed(2)}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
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
                  onTap: () => _editarCantidad(context),
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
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
                        ),
                      ),
                    ),
                  ),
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
          ),
        ],
      ),
    );
  }

  void _editarCantidad(BuildContext context) {
    RegistroApp.info(
      'Botón editar cantidad manual (${item.producto.nombre})',
      tag: 'UX_ACCION',
    );
    final cs = Theme.of(context).colorScheme;
    final ctrl = TextEditingController(text: '${item.cantidad}');
    showDialog<void>(
      context: context,
      builder: (ctx) => _buildCantidadDialog(ctx, cs, ctrl),
    );
  }

  Widget _buildCantidadDialog(
    BuildContext ctx,
    ColorScheme cs,
    TextEditingController ctrl,
  ) {
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Text('Cantidad', style: TextStyle(color: cs.onSurface)),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: TextStyle(color: cs.onSurface),
        decoration: InputDecoration(
          hintText: 'Ej. 100',
          hintStyle: TextStyle(color: cs.onSurfaceVariant),
          enabledBorder: UnderlineInputBorder(
            borderSide: BorderSide(color: cs.primary),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('Cancelar', style: TextStyle(color: cs.onSurfaceVariant)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
          ),
          onPressed: () {
            final nueva = int.tryParse(ctrl.text.trim());
            if (nueva != null) pos.establecerCantidad(index, nueva);
            Navigator.pop(ctx);
          },
          child: const Text('Aplicar'),
        ),
      ],
    );
  }

  void _editarPrecio(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ctrl =
        TextEditingController(text: item.precioActual.toStringAsFixed(2));
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cs.surface,
        title: Text('Precio Especial', style: TextStyle(color: cs.onSurface)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(color: cs.onSurface),
          decoration: InputDecoration(
            prefixText: 'S/. ',
            prefixStyle: TextStyle(color: cs.primary),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: cs.primary),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                Text('Cancelar', style: TextStyle(color: cs.onSurfaceVariant)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
            ),
            onPressed: () {
              final p = double.tryParse(ctrl.text);
              if (p != null && p > 0) pos.setPrecioManual(index, p);
              Navigator.pop(ctx);
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
  }

  void _editarItemCompleto(BuildContext context) {
    if (item.producto.id.startsWith('GEN-')) {
      _mostrarDialogoEdicionGenerico(context);
      return;
    }

    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.outline,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Icon(Icons.edit_outlined, color: cs.onSurfaceVariant),
              title: Text('Ver detalle / Editar precio',
                  style: TextStyle(color: cs.onSurface)),
              onTap: () {
                Navigator.pop(ctx);
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => ModalDetalleProducto(
                    producto: item.producto,
                    onApplyManualPrice: (precio) =>
                        pos.setPrecioManual(index, precio),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.swap_horiz_rounded, color: cs.primary),
              title: Text('Corregir vínculo de código',
                  style: TextStyle(color: cs.primary)),
              subtitle: Text(
                '¿El código escaneado era de otro producto?',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final codigo = item.producto.presentaciones.isNotEmpty
                    ? (item.producto.presentaciones.first.barcode ??
                        item.producto.skuCode)
                    : item.producto.skuCode;
                await showHojaVincularCodigo(
                  context,
                  pos: pos,
                  codigoBarras: codigo,
                  productoAntiguo: item.producto,
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _mostrarDialogoEdicionGenerico(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final nombreCtrl = TextEditingController(text: item.producto.nombre);
    final precioCtrl =
        TextEditingController(text: item.precioActual.toStringAsFixed(2));

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cs.surface,
        title: Text('Editar Producto Rápido',
            style: TextStyle(color: cs.onSurface)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombreCtrl,
              style: TextStyle(color: cs.onSurface),
              decoration: InputDecoration(
                labelText: 'Nombre',
                labelStyle: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: precioCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: TextStyle(color: cs.onSurface),
              decoration: InputDecoration(
                labelText: 'Precio',
                labelStyle: TextStyle(color: cs.onSurfaceVariant),
                prefixText: 'S/. ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final p = double.tryParse(precioCtrl.text.replaceAll(',', '.'));
              if (p != null) {
                pos.editarItemGenerico(index, nombreCtrl.text.trim(), p);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
