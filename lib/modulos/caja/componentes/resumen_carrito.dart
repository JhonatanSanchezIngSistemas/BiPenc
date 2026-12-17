import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/ui/modales/modal_detalle_producto.dart';
import 'hoja_vincular_codigo.dart';

/// REFACTOR: Resumen del carrito en componente reutilizable.
class ResumenCarrito extends StatelessWidget {
  final ProveedorCaja pos;
  final Future<void> Function() onScanProduct;
  const ResumenCarrito({super.key, required this.pos, required this.onScanProduct});

  @override
  Widget build(BuildContext context) {
    if (pos.items.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.shopping_cart_outlined,
                  size: 56, color: TokensColor.textoMuted),
              const SizedBox(height: 10),
              const Text('Carrito vacío',
                  style: TextStyle(color: TokensColor.textoMuted, fontSize: 15)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onScanProduct,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('ESCANEAR PRODUCTO'),
                style: FilledButton.styleFrom(
                  backgroundColor: TokensColor.primarioContenedor,
                  foregroundColor: TokensColor.primario,
                  side: const BorderSide(color: TokensColor.primario),
                ),
              ),
            ],
          ),
        ),
      );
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
}

class FilaItemCarrito extends StatelessWidget {
  final int index;
  final ItemCarrito item;
  final ProveedorCaja pos;
  const FilaItemCarrito({super.key, required this.index, required this.item, required this.pos});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: TokensColor.superficie,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: TokensColor.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => ModalDetalleProducto(producto: item.producto),
                  ),
                  onLongPress: () => _editarItemCompleto(context),
                  child: Container(
                    color: TokensColor.superficieElevada,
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
                        color: TokensColor.textoPrimario.withValues(alpha: 0.65),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close,
                          size: 14, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.producto.nombre,
                  style: const TextStyle(
                      color: TokensColor.textoPrimario,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onLongPress: () => _editarPrecio(context),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('S/.${item.subtotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                              color: TokensColor.primario,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5)),
                      Text('@${item.precioActual.toStringAsFixed(2)}',
                          style: const TextStyle(
                              color: TokensColor.textoSecundario, fontSize: 10.5)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      iconSize: 24,
                      color: TokensColor.textoSecundario,
                      onPressed: () => pos.actualizarCantidad(index, -1),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('${item.cantidad}',
                        style: const TextStyle(
                            color: TokensColor.textoPrimario,
                            fontWeight: FontWeight.bold,
                            fontSize: 14)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      iconSize: 24,
                      color: TokensColor.primario,
                      onPressed: () => pos.actualizarCantidad(index, 1),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _editarPrecio(BuildContext context) {
    final ctrl =
        TextEditingController(text: item.precioActual.toStringAsFixed(2));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TokensColor.superficie,
        title: const Text('Precio Especial',
            style: TextStyle(color: TokensColor.textoPrimario)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(color: TokensColor.textoPrimario),
          decoration: const InputDecoration(
            prefixText: 'S/. ',
            prefixStyle: TextStyle(color: TokensColor.primario),
            enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: TokensColor.bordeFoco)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar',
                  style: TextStyle(color: TokensColor.textoSecundario))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: TokensColor.primario),
            onPressed: () {
              final p = double.tryParse(ctrl.text);
              if (p != null && p > 0) pos.setPrecioManual(index, p);
              Navigator.pop(ctx);
            },
            child: const Text('Aplicar', style: TextStyle(color: Colors.white)),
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

    // Para productos reales: opciones incluyendo edición y corrección de vínculo
    showModalBottomSheet(
      context: context,
      backgroundColor: TokensColor.superficie,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: TokensColor.borde,
                    borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: TokensColor.textoSecundario),
              title: const Text('Ver detalle / Editar precio',
                  style: TextStyle(color: TokensColor.textoPrimario)),
              onTap: () {
                Navigator.pop(ctx);
                showModalBottomSheet(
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
            // Botón Corregir Vínculo — solo si el producto tiene código de barras
            ListTile(
              leading: const Icon(Icons.swap_horiz_rounded,
                  color: TokensColor.primario),
              title: const Text('Corregir vínculo de código',
                  style: TextStyle(color: TokensColor.primario)),
              subtitle: const Text(
                '¿El código escaneado era de otro producto?',
                style: TextStyle(color: TokensColor.textoSecundario, fontSize: 11),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                // Obtener el código de barras actual del primer presentación
                final codigo = item.producto.presentaciones.isNotEmpty
                    ? (item.producto.presentaciones.first.barcode ?? item.producto.skuCode)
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
    final nombreCtrl = TextEditingController(text: item.producto.nombre);
    final precioCtrl =
        TextEditingController(text: item.precioActual.toStringAsFixed(2));

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TokensColor.superficie,
        title: const Text('Editar Producto Rápido',
            style: TextStyle(color: TokensColor.textoPrimario)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombreCtrl,
              style: const TextStyle(color: TokensColor.textoPrimario),
              decoration: const InputDecoration(
                  labelText: 'Nombre',
                  labelStyle: TextStyle(color: TokensColor.textoSecundario)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: precioCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: TokensColor.textoPrimario),
              decoration: const InputDecoration(
                labelText: 'Precio',
                labelStyle: TextStyle(color: TokensColor.textoSecundario),
                prefixText: 'S/. ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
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
