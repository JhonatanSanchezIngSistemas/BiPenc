import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:bipenc/servicios/pdf/cargador_recursos_pdf.dart';
import 'package:bipenc/servicios/pdf/modelos_pdf.dart';
import 'package:bipenc/servicios/pdf/tema_pdf.dart';

/// Constructor del PDF corporativo para el resumen diario de cierre de caja.
class ConstructorCierreCajaPdf {
  ConstructorCierreCajaPdf._();

  /// Genera los bytes del documento PDF de resumen de cierre de caja.
  static Future<Uint8List> construirBytes({
    required String fechaStr,
    required double total,
    required double efectivo,
    required double yapePlin,
    required int ventas,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
  }) async {
    final empresa = await CargadorRecursosPdf.resolverEmpresa(null, null);
    final logo = await CargadorRecursosPdf.cargarLogo(empresa.logoUrl);
    final pdf = pw.Document(
      title: 'Cierre de Caja $fechaStr',
      author: empresa.razonSocial,
    );
    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => _construirCuerpo(
          empresa: empresa,
          logo: logo,
          fechaStr: fechaStr,
          ventas: ventas,
          efectivo: efectivo,
          yapePlin: yapePlin,
          total: total,
        ),
      ),
    );
    return pdf.save();
  }

  static pw.Widget _construirCuerpo({
    required EmpresaPdf empresa,
    required pw.MemoryImage? logo,
    required String fechaStr,
    required int ventas,
    required double efectivo,
    required double yapePlin,
    required double total,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _construirEncabezado(empresa, logo),
        pw.SizedBox(height: 10),
        pw.Container(height: 2, color: TemaPdf.gold),
        pw.SizedBox(height: 14),
        _construirTitulo(fechaStr),
        pw.SizedBox(height: 12),
        _construirTotales(
          ventas: ventas,
          efectivo: efectivo,
          yapePlin: yapePlin,
          total: total,
        ),
        pw.SizedBox(height: 18),
        if (empresa.footerText.isNotEmpty)
          pw.Text(
            empresa.footerText,
            style: const pw.TextStyle(fontSize: 8.5, color: TemaPdf.muted),
          ),
      ],
    );
  }

  static pw.Widget _construirEncabezado(
    EmpresaPdf empresa,
    pw.MemoryImage? logo,
  ) {
    return pw.Row(
      children: [
        if (logo != null) ...[
          pw.Image(logo, width: 52, height: 52, fit: pw.BoxFit.contain),
          pw.SizedBox(width: 10),
        ],
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              empresa.razonSocial.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: TemaPdf.navy,
              ),
            ),
            pw.Text(
              'R.U.C.: ${empresa.ruc}',
              style: const pw.TextStyle(fontSize: 9, color: TemaPdf.muted),
            ),
            pw.Text(
              empresa.direccion,
              style: const pw.TextStyle(fontSize: 9, color: TemaPdf.muted),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _construirTitulo(String fechaStr) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'RESUMEN DE CIERRE DE CAJA',
          style: pw.TextStyle(
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
            color: TemaPdf.navy,
          ),
        ),
        pw.Text(
          'Fecha: $fechaStr',
          style: const pw.TextStyle(fontSize: 10, color: TemaPdf.muted),
        ),
      ],
    );
  }

  static pw.Widget _construirTotales({
    required int ventas,
    required double efectivo,
    required double yapePlin,
    required double total,
  }) {
    return pw.Column(
      children: [
        _construirLineaResumen('Cantidad de Ventas', ventas.toString()),
        _construirLineaResumen('Efectivo', 'S/ ${efectivo.toStringAsFixed(2)}'),
        _construirLineaResumen(
          'Yape / Plin',
          'S/ ${yapePlin.toStringAsFixed(2)}',
        ),
        pw.Divider(thickness: 0.8, color: TemaPdf.navy),
        _construirLineaResumen(
          'TOTAL RECAUDADO',
          'S/ ${total.toStringAsFixed(2)}',
          bold: true,
        ),
      ],
    );
  }

  static pw.Widget _construirLineaResumen(
    String label,
    String value, {
    bool bold = false,
  }) {
    final estilo = pw.TextStyle(
      fontSize: 10.5,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      color: bold ? TemaPdf.navy : TemaPdf.ink,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: estilo),
          pw.Text(value, style: estilo),
        ],
      ),
    );
  }
}
