import 'package:flutter/material.dart';

import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';

/// Muestra un diálogo con la vista previa en texto plano del ticket de prueba.
Future<void> mostrarPreviewTicketImpresora(BuildContext context) {
  final dummyItem = ItemCarrito(
    producto: Producto(
      id: 'p1',
      skuCode: 'SKU001',
      nombre: 'Producto Demo',
      presentaciones: const [],
    ),
    presentacion: Presentacion.unit,
    cantidad: 1,
  );
  final text = ServicioImpresion.renderTicketPreview(
    items: [dummyItem],
    total: dummyItem.subtotal,
    serie: 'B001',
    correlativo: 'TEST-001',
    cliente: 'Cliente Demo',
    vendedor: 'Preview',
    metodoPago: 'efectivo',
    montoRecibido: 10,
    vuelto: 4.5,
  );
  return showDialog<void>(
    context: context,
    builder: (ctx) => _DialogoPreviewTicket(texto: text),
  );
}

class _DialogoPreviewTicket extends StatelessWidget {
  const _DialogoPreviewTicket({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Text('Preview Ticket', style: TextStyle(color: cs.onSurface)),
      content: SingleChildScrollView(
        child: Text(
          texto,
          style: TextStyle(
            fontFamily: 'monospace',
            color: cs.onSurface,
            fontSize: 12,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cerrar', style: TextStyle(color: cs.primary)),
        ),
      ],
    );
  }
}
