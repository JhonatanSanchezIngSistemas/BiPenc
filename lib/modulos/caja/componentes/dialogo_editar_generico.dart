import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Muestra el diálogo para editar o eliminar un producto genérico del carrito.
Future<void> showDialogoEditarGenerico(
  BuildContext context, {
  required int index,
  required ItemCarrito item,
  required ProveedorCaja pos,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => DialogoEditarGenerico(index: index, item: item, pos: pos),
  );
}

/// Diálogo de edición rápida para ítems genéricos (`GEN-*`) en el carrito.
class DialogoEditarGenerico extends StatefulWidget {
  /// Índice del ítem dentro del carrito activo.
  final int index;

  /// Datos actuales del ítem genérico.
  final ItemCarrito item;

  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Crea el diálogo de edición para [item] en [index].
  const DialogoEditarGenerico({
    super.key,
    required this.index,
    required this.item,
    required this.pos,
  });

  @override
  State<DialogoEditarGenerico> createState() => _DialogoEditarGenericoState();
}

class _DialogoEditarGenericoState extends State<DialogoEditarGenerico> {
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
      title: Text(
        'Editar producto rápido',
        style: TextStyle(color: cs.onSurface),
      ),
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
