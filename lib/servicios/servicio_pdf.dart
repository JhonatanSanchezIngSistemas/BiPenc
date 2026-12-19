import 'dart:io';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:share_plus/share_plus.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/pdf/constructor_cierre_caja_pdf.dart';
import 'package:bipenc/servicios/pdf/constructor_comprobante_a4.dart';
import 'package:bipenc/servicios/pdf/formateador_pdf.dart';
import 'package:bipenc/servicios/pdf/modelos_pdf.dart';

/// Fachada pública para generar y compartir comprobantes PDF A4 y cierres.
class ServicioPdf {
  /// Genera el comprobante PDF y lo guarda en el directorio temporal.
  static Future<File> generateVentaPdf({
    required List<ItemCarrito> items,
    required double total,
    required String vendedor,
    required String correlativo,
    String? ventaId,
    String? cliente,
    String? dniRuc,
    String tipo = 'BOLETA ELECTRÓNICA',
    String? metodoPago,
    double tasaIgv = 0.18,
    double? subtotalSinIgv,
    double? igvValue,
    String? qrData,
    String? hashCpb,
    double? montoRecibido,
    double? vuelto,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    DateTime? fechaEmision,
    String? estadoSunat,
    double? opExonerada,
    double? opInafecta,
    String? direccionCliente,
    Map<String, dynamic>? empresaConfigOverride,
    ConfiguracionNegocio? configNegocio,
  }) async {
    final bytes = await buildVentaPdfBytes(
      items: items,
      total: total,
      vendedor: vendedor,
      correlativo: correlativo,
      ventaId: ventaId,
      cliente: cliente,
      dniRuc: dniRuc,
      tipo: tipo,
      metodoPago: metodoPago,
      tasaIgv: tasaIgv,
      subtotalSinIgv: subtotalSinIgv,
      igvValue: igvValue,
      qrData: qrData,
      hashCpb: hashCpb,
      montoRecibido: montoRecibido,
      vuelto: vuelto,
      pageFormat: pageFormat,
      fechaEmision: fechaEmision,
      estadoSunat: estadoSunat,
      opExonerada: opExonerada,
      opInafecta: opInafecta,
      direccionCliente: direccionCliente,
      empresaConfigOverride: empresaConfigOverride,
      configNegocio: configNegocio,
    );
    final safeCorr = correlativo.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return _escribirArchivoTemporal('BIPENC_$safeCorr.pdf', bytes);
  }

  /// Construye los bytes PDF oficiales A4 para Factura, Boleta o Nota de Venta.
  static Future<Uint8List> buildVentaPdfBytes({
    required List<ItemCarrito> items,
    required double total,
    required String vendedor,
    required String correlativo,
    String? ventaId,
    String? cliente,
    String? dniRuc,
    String tipo = 'BOLETA ELECTRÓNICA',
    String? metodoPago,
    double tasaIgv = 0.18,
    double? subtotalSinIgv,
    double? igvValue,
    String? qrData,
    String? hashCpb,
    double? montoRecibido,
    double? vuelto,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    DateTime? fechaEmision,
    String? estadoSunat,
    double? opExonerada,
    double? opInafecta,
    String? direccionCliente,
    Map<String, dynamic>? empresaConfigOverride,
    ConfiguracionNegocio? configNegocio,
  }) {
    final datos = DatosComprobantePdf(
      items: items,
      total: total,
      vendedor: vendedor,
      correlativo: correlativo,
      ventaId: ventaId,
      cliente: cliente,
      dniRuc: dniRuc,
      tipo: tipo,
      metodoPago: metodoPago,
      tasaIgv: tasaIgv,
      subtotalSinIgv: subtotalSinIgv,
      igvValue: igvValue,
      qrData: qrData,
      hashCpb: hashCpb,
      montoRecibido: montoRecibido,
      vuelto: vuelto,
      pageFormat: pageFormat,
      fechaEmision: fechaEmision,
      estadoSunat: estadoSunat,
      opExonerada: opExonerada,
      opInafecta: opInafecta,
      direccionCliente: direccionCliente,
      empresaConfigOverride: empresaConfigOverride,
      configNegocio: configNegocio,
    );
    return ConstructorComprobanteA4.construirBytes(datos);
  }

  /// Genera el PDF corporativo del resumen diario de cierre de caja.
  static Future<File> generateResumenCierrePdf({
    required DateTime fecha,
    required double total,
    required double efectivo,
    required double yapePlin,
    required int ventas,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
  }) async {
    final fechaStr = DateFormat('dd/MM/yyyy').format(fecha);
    final bytes = await ConstructorCierreCajaPdf.construirBytes(
      fechaStr: fechaStr,
      total: total,
      efectivo: efectivo,
      yapePlin: yapePlin,
      ventas: ventas,
      pageFormat: pageFormat,
    );
    final safeDate = fechaStr.replaceAll(RegExp(r'[^0-9]'), '');
    return _escribirArchivoTemporal('BIPENC_CIERRE_$safeDate.pdf', bytes);
  }

  /// Comparte un archivo PDF generado usando el selector nativo del sistema.
  static Future<void> shareVentaPdf(File file) async {
    await Share.shareXFiles([XFile(file.path)], text: 'Comprobante BiPenc');
  }

  /// Formatea el correlativo SUNAT al estándar `SERIE-00000008`.
  static String formatearCorrelativo(String correlativo) =>
      FormateadorPdf.formatearCorrelativo(correlativo);

  /// Convierte un monto en soles a su expresión legal (`SON: ... SOLES`).
  static String convertirMontoALetras(double monto) =>
      FormateadorPdf.convertirMontoALetras(monto);

  static Future<File> _escribirArchivoTemporal(
    String nombreArchivo,
    Uint8List bytes,
  ) async {
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$nombreArchivo');
    await file.writeAsBytes(bytes);
    return file;
  }
}
