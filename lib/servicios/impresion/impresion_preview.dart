import 'package:bipenc/modulos/caja/proveedor_caja.dart';

import 'impresion_formato.dart';

/// Generador de vista previa textual de comprobantes para UI y pruebas.
class ImpresionPreview {
  ImpresionPreview._();

  /// Construye la vista previa textual del ticket para UI y pruebas unitarias.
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
    if (esNotaVenta) sb.writeln('ESTE DOCUMENTO NO TIENE VALIDEZ TRIBUTARIA');
    return sb.toString();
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
