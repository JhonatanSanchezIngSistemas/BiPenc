import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/modulos/reportes/componentes/dialogos_boleta.dart';
import 'package:bipenc/servicios/impresion/impresion_ticket_secciones.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';

/// Muestra un diálogo con la vista previa detallada idéntica a la impresora térmica.
Future<void> mostrarPreviewTicketImpresora(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final config = await ImpresionTicketSecciones.leerConfigNegocio(prefs);
  final is80mm = (prefs.getString('thermal_paper_size') ?? '80').trim() == '80';
  final terminosPref = (prefs.getString('thermal_terminos') ?? '').trim();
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
  final text = ServicioImpresion.renderTicketDetallado(
    config: config,
    items: [dummyItem],
    total: dummyItem.subtotal,
    serie: config.serie,
    correlativo: '${config.serie}-00001',
    cliente: 'PUBLICO GENERAL',
    tipo: 'NOTA DE VENTA',
    vendedor: 'PREVIEW',
    metodoPago: 'efectivo',
    montoRecibido: 10,
    vuelto: 10 - dummyItem.subtotal,
    is80mm: is80mm,
    terminosPref: terminosPref,
  );
  if (!context.mounted) return;
  await DialogosBoleta.mostrarPreviewTicket(context, text);
}
