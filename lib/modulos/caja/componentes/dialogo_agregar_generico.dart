import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Resultado capturado al crear un producto rápido manual desde Caja.
typedef DatosProductoGenerico = ({String nombre, int cantidad, double precio});

/// Muestra el diálogo para agregar un producto rápido sin código de barras.
Future<DatosProductoGenerico?> showDialogoAgregarGenerico(
  BuildContext context,
) {
  return showDialog<DatosProductoGenerico>(
    context: context,
    builder: (_) => const DialogoAgregarGenerico(),
  );
}

/// Diálogo para capturar nombre, cantidad y precio de un producto genérico.
class DialogoAgregarGenerico extends StatefulWidget {
  /// Crea el diálogo para registrar un producto rápido.
  const DialogoAgregarGenerico({super.key});

  @override
  State<DialogoAgregarGenerico> createState() => _DialogoAgregarGenericoState();
}

class _DialogoAgregarGenericoState extends State<DialogoAgregarGenerico> {
  final _nombreCtrl = TextEditingController(text: 'Producto rápido');
  final _cantidadCtrl = TextEditingController(text: '1');
  final _precioCtrl = TextEditingController(text: '1.00');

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
      title: Text('Producto rápido', style: TextStyle(color: cs.onSurface)),
      content: _buildCampos(cs),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _confirmar,
          child: const Text('Agregar'),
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

  void _confirmar() {
    final nombre = _nombreCtrl.text.trim();
    final cantRaw = int.tryParse(_cantidadCtrl.text.trim()) ?? 1;
    final precioRaw = double.tryParse(_precioCtrl.text.replaceAll(',', '.'));
    Navigator.pop<DatosProductoGenerico>(context, (
      nombre: nombre.isEmpty ? 'Producto rápido' : nombre,
      cantidad: cantRaw < 1 ? 1 : cantRaw,
      precio: (precioRaw != null && precioRaw > 0) ? precioRaw : 1.0,
    ));
  }
}
