import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Muestra el diálogo modal para editar manualmente la cantidad de un ítem.
void showDialogoCantidadItem(
  BuildContext context, {
  required ProveedorCaja pos,
  required int index,
  required ItemCarrito item,
}) {
  RegistroApp.info(
    'Botón editar cantidad manual (${item.producto.nombre})',
    tag: 'UX_ACCION',
  );
  showDialog<void>(
    context: context,
    builder: (_) => _DialogoCantidadItem(pos: pos, index: index, item: item),
  );
}

/// Muestra el diálogo modal para aplicar un precio especial a un ítem.
void showDialogoPrecioItem(
  BuildContext context, {
  required ProveedorCaja pos,
  required int index,
  required ItemCarrito item,
}) {
  showDialog<void>(
    context: context,
    builder: (_) => _DialogoPrecioItem(pos: pos, index: index, item: item),
  );
}

class _DialogoCantidadItem extends StatefulWidget {
  final ProveedorCaja pos;
  final int index;
  final ItemCarrito item;

  const _DialogoCantidadItem({
    required this.pos,
    required this.index,
    required this.item,
  });

  @override
  State<_DialogoCantidadItem> createState() => _DialogoCantidadItemState();
}

class _DialogoCantidadItemState extends State<_DialogoCantidadItem> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.item.cantidad}');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Text('Cantidad', style: TextStyle(color: cs.onSurface)),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: TextStyle(
          color: cs.onSurface,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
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
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar', style: TextStyle(color: cs.onSurfaceVariant)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
          ),
          onPressed: () {
            final nueva = int.tryParse(_ctrl.text.trim());
            if (nueva != null) widget.pos.establecerCantidad(widget.index, nueva);
            Navigator.pop(context);
          },
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}

class _DialogoPrecioItem extends StatefulWidget {
  final ProveedorCaja pos;
  final int index;
  final ItemCarrito item;

  const _DialogoPrecioItem({
    required this.pos,
    required this.index,
    required this.item,
  });

  @override
  State<_DialogoPrecioItem> createState() => _DialogoPrecioItemState();
}

class _DialogoPrecioItemState extends State<_DialogoPrecioItem> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.item.precioActual.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Text('Precio Especial', style: TextStyle(color: cs.onSurface)),
      content: TextField(
        controller: _ctrl,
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
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar', style: TextStyle(color: cs.onSurfaceVariant)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
          ),
          onPressed: () {
            final p = double.tryParse(_ctrl.text.replaceAll(',', '.'));
            if (p != null && p > 0) widget.pos.setPrecioManual(widget.index, p);
            Navigator.pop(context);
          },
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}
