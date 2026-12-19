import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/ui/modales/modal_detalle_producto.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'hoja_vincular_codigo.dart';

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

  /// Constructor estándar.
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
              label: const Text('+ Producto rápido',
                  overflow: TextOverflow.ellipsis),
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
      _mostrarDialogoEdicionGenerico(context);
      return;
    }
    _editarItemCompleto(context);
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
            onTap: () => _editarCantidad(context),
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
          style: TextStyle(
            color: cs.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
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
              final p = double.tryParse(ctrl.text.replaceAll(',', '.'));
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
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _buildSheetOpcionesItem(context, ctx, cs),
    );
  }

  Widget _buildSheetOpcionesItem(
    BuildContext parentCtx,
    BuildContext sheetCtx,
    ColorScheme cs,
  ) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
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
            _buildOpcionEditarPrecio(parentCtx, sheetCtx, cs),
            _buildOpcionEditarCantidad(parentCtx, sheetCtx, cs),
            _buildOpcionVincularCodigo(parentCtx, sheetCtx, cs),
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

  Widget _buildOpcionEditarPrecio(
    BuildContext parentCtx,
    BuildContext sheetCtx,
    ColorScheme cs,
  ) {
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

  Widget _buildOpcionEditarCantidad(
    BuildContext parentCtx,
    BuildContext sheetCtx,
    ColorScheme cs,
  ) {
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
        _editarCantidad(parentCtx);
      },
    );
  }

  Widget _buildOpcionVincularCodigo(
    BuildContext parentCtx,
    BuildContext sheetCtx,
    ColorScheme cs,
  ) {
    return ListTile(
      leading: Icon(Icons.swap_horiz_rounded, color: cs.primary),
      title:
          Text('Corregir vínculo de código', style: TextStyle(color: cs.primary)),
      subtitle: Text(
        'El código escaneado era de otro producto',
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
      ),
      onTap: () async {
        Navigator.pop(sheetCtx);
        final codigo = item.producto.presentaciones.isNotEmpty
            ? (item.producto.presentaciones.first.barcode ??
                item.producto.skuCode)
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

  void _mostrarDialogoEdicionGenerico(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _DialogoEditarGenerico(
        index: index,
        item: item,
        pos: pos,
      ),
    );
  }
}

class _DialogoEditarGenerico extends StatefulWidget {
  final int index;
  final ItemCarrito item;
  final ProveedorCaja pos;

  const _DialogoEditarGenerico({
    required this.index,
    required this.item,
    required this.pos,
  });

  @override
  State<_DialogoEditarGenerico> createState() => _DialogoEditarGenericoState();
}

class _DialogoEditarGenericoState extends State<_DialogoEditarGenerico> {
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _cantidadCtrl;
  late final TextEditingController _precioCtrl;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController(text: widget.item.producto.nombre);
    _cantidadCtrl = TextEditingController(text: '${widget.item.cantidad}');
    _precioCtrl = TextEditingController(
      text: widget.item.precioActual.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _cantidadCtrl.dispose();
    _precioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Text('Editar producto rápido',
          style: TextStyle(color: cs.onSurface)),
      content: _buildCampos(cs),
      actions: [
        TextButton(
          onPressed: _eliminar,
          style: TextButton.styleFrom(foregroundColor: TokensColor.error),
          child: const Text('Eliminar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar', style: TextStyle(color: cs.onSurfaceVariant)),
        ),
        FilledButton(
          onPressed: _guardar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }

  Widget _buildCampos(ColorScheme cs) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _nombreCtrl,
          style: TextStyle(color: cs.onSurface),
          decoration: InputDecoration(
            labelText: 'Nombre',
            labelStyle: TextStyle(color: cs.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _cantidadCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(
            color: cs.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            labelText: 'Cantidad',
            labelStyle: TextStyle(color: cs.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _precioCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(
            color: cs.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            labelText: 'Precio',
            labelStyle: TextStyle(color: cs.onSurfaceVariant),
            prefixText: 'S/. ',
          ),
        ),
      ],
    );
  }

  void _eliminar() {
    RegistroApp.info(
      'Eliminar producto rápido (${widget.item.producto.nombre})',
      tag: 'UX_ACCION',
    );
    widget.pos.eliminarItem(widget.index);
    Navigator.pop(context);
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    final precio = double.tryParse(_precioCtrl.text.replaceAll(',', '.'));
    final cant = int.tryParse(_cantidadCtrl.text.trim());
    RegistroApp.info('Guardar edición producto rápido', tag: 'UX_ACCION');

    if (precio != null && precio > 0) {
      final nombreFinal = nombre.isEmpty ? widget.item.producto.nombre : nombre;
      widget.pos.editarItemGenerico(widget.index, nombreFinal, precio);
    }
    if (cant != null && cant >= 1 && cant != widget.item.cantidad) {
      await widget.pos.establecerCantidad(widget.index, cant);
    }
    if (mounted) Navigator.pop(context);
  }
}
