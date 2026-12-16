import 'package:intl/intl.dart';
import 'package:bipenc/datos/modelos/sunat/comprobante_electronico.dart';

/// Generador del texto canonico para codigos QR de comprobantes electronicos SUNAT.
/// Cumple con la Resolucion de Superintendencia N.° 097-2012/SUNAT y anexos.
abstract final class GeneradorQrSunat {
  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');

  /// Construye la cadena canonica de 10 campos delimitados por pleca (|).
  static String construirCadena({
    required String rucEmisor,
    required String tipoComprobante,
    required String serie,
    required dynamic correlativo,
    required double totalIgv,
    required double totalVenta,
    required DateTime fechaEmision,
    required String tipoDocCliente,
    required String numDocCliente,
    String? hashDigest,
  }) {
    final numStr = correlativo is int
        ? correlativo.toString().padLeft(8, '0')
        : correlativo.toString();

    final docClienteClean =
        numDocCliente.trim().isEmpty ? '-' : numDocCliente.trim();
    final hashClean = (hashDigest ?? '').trim();

    final campos = [
      rucEmisor.trim(),
      tipoComprobante.trim(),
      serie.trim().toUpperCase(),
      numStr,
      totalIgv.toStringAsFixed(2),
      totalVenta.toStringAsFixed(2),
      _dateFormat.format(fechaEmision),
      tipoDocCliente.trim(),
      docClienteClean,
      hashClean,
    ];

    return campos.join('|');
  }

  /// Construye la cadena canonica directamente desde un [ComprobanteElectronico].
  static String desdeComprobante(ComprobanteElectronico c) {
    return construirCadena(
      rucEmisor: c.emisor.ruc,
      tipoComprobante: c.tipoComprobante.codigo,
      serie: c.serie,
      correlativo: c.numero,
      totalIgv: c.igv,
      totalVenta: c.total,
      fechaEmision: c.fechaEmision,
      tipoDocCliente: c.cliente.tipoDocumento.codigo,
      numDocCliente: c.cliente.numeroDocumento,
      hashDigest: c.digestValue,
    );
  }
}
