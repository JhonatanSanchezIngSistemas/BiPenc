import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/utilidades/alias.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';

import 'impresion_formato.dart';

/// Generador de vista previa textual y detallada de comprobantes termicos.
class ImpresionPreview {
  ImpresionPreview._();

  static const String _terminosDefault =
      'CAMBIOS Y DEVOLUCIONES: Max. 48h con boleta/ticket y producto sin uso en empaque original. Luces probadas en tienda o liquidacion no tienen cambio.';

  /// Construye la vista previa textual compacta para pruebas unitarias.
  static String buildTicketPreview({
    required List<ItemCarrito> items,
    required double total,
    required String serie,
    String? correlativo,
    String? cliente,
    String? dniRuc,
    String tipo = 'TICKET',
    String? vendedor,
    String turnoEstado = 'Abierto',
    String? metodoPago,
    double? montoRecibido,
    double? vuelto,
    double? subtotalSinIgv,
    double? igvValue,
    double tasaIgv = 0.18,
    DateTime? fechaVenta,
  }) {
    final fecha =
        ImpresionFormato.formatFechaTicket(fechaVenta ?? DateTime.now());
    final correlativoFinal = (correlativo != null && correlativo.contains('-'))
        ? correlativo
        : '$serie-${correlativo ?? "00000"}';
    final subtotal = subtotalSinIgv ?? (total / (1 + tasaIgv));
    final igv = igvValue ?? (total - subtotal);
    final totalItems = items.fold<int>(0, (s, i) => s + i.cantidad);
    final sb = StringBuffer()
      ..writeln(fecha)
      ..writeln(tipo.toUpperCase())
      ..writeln(correlativoFinal)
      ..writeln('Cliente: ${(cliente ?? "PUBLICO GENERAL").toUpperCase()}');

    _escribirMetadatos(
      sb,
      dniRuc: dniRuc,
      vendedor: vendedor,
      turnoEstado: turnoEstado,
      metodoPago: metodoPago,
    );
    sb
      ..writeln('Items: $totalItems')
      ..writeln('Subtotal: ${subtotal.toStringAsFixed(2)}')
      ..writeln('IGV: ${igv.toStringAsFixed(2)}');
    _escribirEfectivo(
      sb,
      total: total,
      metodoPago: metodoPago,
      montoRecibido: montoRecibido,
      vuelto: vuelto,
    );
    sb.writeln('TOTAL: ${total.toStringAsFixed(2)}');
    final esNotaVenta = tipo.toUpperCase().contains('NOTA');
    if (correlativoFinal.contains('-') && !esNotaVenta) sb.writeln('QR: SI');
    if (esNotaVenta) sb.writeln('NOTA DE VENTA - CONTROL INTERNO');
    return sb.toString();
  }

  /// Construye la vista previa identica al ticket termico impreso (80 mm / 58 mm),
  /// respetando el vendedor original, columnas de items, totales y pie legal.
  static String renderTicketDetallado({
    required ConfiguracionNegocio config,
    required List<ItemCarrito> items,
    required double total,
    required String serie,
    String? correlativo,
    String? cliente,
    String? dniRuc,
    String tipo = 'TICKET',
    String? vendedor,
    String? metodoPago,
    double? montoRecibido,
    double? vuelto,
    double? subtotalSinIgv,
    double? igvValue,
    double tasaIgv = 0.18,
    DateTime? fechaVenta,
    bool is80mm = true,
    bool tieneHashSunat = false,
    String terminosPref = '',
  }) {
    final w = is80mm ? 46 : 31;
    final sb = StringBuffer();
    final upperNombre = config.nombre.toUpperCase();
    final razon =
        upperNombre.contains('E.I.R.L') ? upperNombre : '$upperNombre E.I.R.L.';
    _centrar(sb, razon, w);
    _centrar(sb, 'RUC: ${config.ruc}', w);
    _centrar(sb, config.direccion, w);
    if (config.telefono.isNotEmpty) {
      _centrar(sb, 'WhatsApp: ${config.telefono}', w);
    }
    sb.writeln('=' * w);

    final correlativoFinal = (correlativo != null && correlativo.contains('-'))
        ? correlativo
        : '$serie-${correlativo ?? "00000"}';
    _centrar(
      sb,
      ImpresionFormato.formatFechaTicket(fechaVenta ?? DateTime.now()),
      w,
    );
    sb.writeln();
    _centrar(sb, ImpresionFormato.normalizeForEscPos(tipo.toUpperCase()), w);
    _centrar(sb, correlativoFinal, w);
    sb.writeln();

    final clienteTxt = ImpresionFormato.normalizeForEscPos(
      'Cliente: ${(cliente ?? "PUBLICO GENERAL").toUpperCase()}',
    );
    for (final line in ImpresionFormato.wrapText(clienteTxt, w)) {
      sb.writeln(line);
    }
    if (dniRuc != null && dniRuc.isNotEmpty && dniRuc != '00000000') {
      sb.writeln('${ImpresionFormato.labelDocumento(dniRuc)}: $dniRuc');
    }
    if (vendedor != null && vendedor.trim().isNotEmpty) {
      sb.writeln('Atendido: ${Alias.primerNombre(vendedor)}');
    }
    if (metodoPago != null && metodoPago.isNotEmpty) {
      sb.writeln('Pago: ${ImpresionFormato.labelMetodoPago(metodoPago)}');
    }
    sb.writeln('-' * w);

    _escribirTablaItemsDetallada(sb, items: items, is80mm: is80mm, w: w);
    sb.writeln('-' * w);

    final desglose = CalculadorFiscal.desglosar(total, tasa: tasaIgv);
    final subtotal = subtotalSinIgv ?? desglose.operacionGravada;
    final igv = igvValue ?? desglose.igv;
    final igvLabel = (tasaIgv * 100).toStringAsFixed(0);
    sb.writeln(ImpresionFormato.lineTotal('OP. GRAVADA', subtotal, width: w));
    if (metodoPago != null &&
        metodoPago.toLowerCase() == 'efectivo' &&
        montoRecibido != null &&
        montoRecibido > 0) {
      final vueltoCalc =
          (vuelto ?? (montoRecibido - total)).clamp(0, double.infinity);
      sb.writeln(ImpresionFormato.lineTotal('Recibido', montoRecibido, width: w));
      sb.writeln(ImpresionFormato.lineTotal('Vuelto', vueltoCalc, width: w));
    }
    sb.writeln(ImpresionFormato.lineTotal('IGV ($igvLabel%)', igv, width: w));
    sb.writeln();
    sb.writeln(ImpresionFormato.lineTotal('TOTAL A PAGAR', total, width: w));
    _centrar(sb, 'SON: ${total.toStringAsFixed(2)} SOLES', w);

    final esNotaVenta = tipo.toUpperCase().contains('NOTA') ||
        tipo.toUpperCase().contains('TICKET');
    final esFactura = tipo.toUpperCase().contains('FACTURA');
    sb.writeln('-' * w);
    if (esNotaVenta) {
      _centrar(sb, 'NOTA DE VENTA - CONTROL INTERNO', w);
    } else {
      final docTitulo = esFactura
          ? 'FACTURA ELECTRONICA'
          : 'BOLETA DE VENTA ELECTRONICA';
      if (tieneHashSunat) {
        _centrar(sb, 'REPRESENTACION IMPRESA DE LA', w);
        _centrar(sb, docTitulo, w);
        _centrar(sb, 'Consulte en sunat.gob.pe', w);
      } else {
        _centrar(sb, '$docTitulo - PENDIENTE SUNAT', w);
        _centrar(sb, 'Se validara al sincronizar en sunat.gob.pe', w);
      }
    }
    final msg = config.mensajeDespedida.trim().isNotEmpty
        ? config.mensajeDespedida.trim()
        : 'Gracias por su preferencia';
    final msgLower = msg.toLowerCase();
    if (!esNotaVenta &&
        !msgLower.contains('1993') &&
        !msgLower.contains('precios justos')) {
      _centrar(sb, 'Desde 1993 vendiendo a precios justos', w);
    }
    _centrar(sb, msg, w);
    sb.writeln('-' * w);
    _centrar(sb, terminosPref.isNotEmpty ? terminosPref : _terminosDefault, w);
    return sb.toString().trimRight();
  }

  static void _escribirTablaItemsDetallada(
    StringBuffer sb, {
    required List<ItemCarrito> items,
    required bool is80mm,
    required int w,
  }) {
    if (items.isEmpty) {
      _centrar(sb, '(Sin detalle de productos)', w);
      return;
    }
    if (is80mm && w >= 46) {
      sb.writeln(
        '${'CNT'.padRight(4)}${'DESCRIPCION'.padRight(24)}'
        '${'P.UNIT'.padLeft(9)}${'IMPORTE'.padLeft(9)}',
      );
      sb.writeln('-' * w);
      for (final item in items) {
        for (final line in ImpresionFormato.buildItemLines4Col(item)) {
          sb.writeln(line);
        }
      }
      return;
    }
    const qtyCol = 4;
    const amountCol = 12;
    final productCol = (w - qtyCol - amountCol - 2).clamp(10, 40);
    sb.writeln(
      '${'CANT'.padRight(qtyCol)} ${'PRODUCTO'.padRight(productCol)} '
      '${'IMPORTE'.padLeft(amountCol)}',
    );
    sb.writeln('-' * w);
    for (final item in items) {
      final lines = ImpresionFormato.buildItemLines(
        item: item,
        qtyCol: qtyCol,
        productCol: productCol,
        amountCol: amountCol,
        lineWidth: w,
      );
      for (final line in lines) {
        sb.writeln(line);
      }
    }
  }

  static void _centrar(StringBuffer sb, String raw, int width) {
    final norm = ImpresionFormato.normalizeForEscPos(raw);
    for (final line in ImpresionFormato.wrapText(norm, width)) {
      final pad = ((width - line.length) / 2).floor().clamp(0, width);
      sb.writeln('${' ' * pad}$line');
    }
  }

  static void _escribirMetadatos(
    StringBuffer sb, {
    required String? dniRuc,
    required String? vendedor,
    required String turnoEstado,
    required String? metodoPago,
  }) {
    if (dniRuc != null && dniRuc.isNotEmpty && dniRuc != '00000000') {
      sb.writeln('${ImpresionFormato.labelDocumento(dniRuc)}: $dniRuc');
    }
    if (vendedor != null && vendedor.isNotEmpty) {
      sb
        ..writeln('Atendido: $vendedor')
        ..writeln('Turno: $turnoEstado');
    }
    if (metodoPago != null && metodoPago.isNotEmpty) {
      sb.writeln('Pago: ${ImpresionFormato.labelMetodoPago(metodoPago)}');
    }
  }

  static void _escribirEfectivo(
    StringBuffer sb, {
    required double total,
    required String? metodoPago,
    required double? montoRecibido,
    required double? vuelto,
  }) {
    final esEfectivo = metodoPago != null &&
        metodoPago.toLowerCase() == 'efectivo' &&
        montoRecibido != null &&
        montoRecibido > 0;
    if (!esEfectivo) return;
    final vueltoCalc =
        (vuelto ?? (montoRecibido - total)).clamp(0, double.infinity);
    sb
      ..writeln('Recibido: ${montoRecibido.toStringAsFixed(2)}')
      ..writeln('Vuelto: ${vueltoCalc.toStringAsFixed(2)}');
  }
}
