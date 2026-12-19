import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:bipenc/servicios/pdf/formateador_pdf.dart';
import 'package:bipenc/servicios/pdf/modelos_pdf.dart';
import 'package:bipenc/servicios/pdf/tema_pdf.dart';

/// Constructor de los bloques de totales fiscales y pie legal SUNAT en A4.
class TotalesPieA4 {
  TotalesPieA4._();

  /// Construye el bloque inferior de monto en letras, recibido/vuelto y totales.
  static pw.Widget construirBloqueTotales({
    required TotalesFiscalPdf totales,
    required double tasaIgv,
    double? montoRecibido,
    double? vuelto,
  }) {
    final igvPct = (tasaIgv * 100).round();
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _construirColumnaLetras(
          total: totales.total,
          montoRecibido: montoRecibido,
          vuelto: vuelto,
        ),
        pw.SizedBox(width: 14),
        _construirResumenFiscal(totales, igvPct),
      ],
    );
  }

  /// Construye el bloque final con código QR, leyenda SUNAT y términos PDF.
  static pw.Widget construirPieSunat({
    required String qrString,
    required DocMetaPdf doc,
    required EmpresaPdf empresa,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: TemaPdf.bgLight,
        border: pw.Border.all(color: TemaPdf.border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          _construirMarcoQr(qrString),
          pw.SizedBox(width: 12),
          pw.Expanded(child: _construirTextoLegalSunat(doc, empresa)),
        ],
      ),
    );
  }

  static pw.Widget _construirColumnaLetras({
    required double total,
    double? montoRecibido,
    double? vuelto,
  }) {
    final enLetras = FormateadorPdf.convertirMontoALetras(total);
    return pw.Expanded(
      flex: 6,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: pw.BoxDecoration(
              color: TemaPdf.goldSoft,
              border: pw.Border.all(color: TemaPdf.gold, width: 1.0),
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Text(
              enLetras,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: TemaPdf.navy,
              ),
            ),
          ),
          if (montoRecibido != null && montoRecibido > 0) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              _textoPagoRecibido(montoRecibido, vuelto),
              style: const pw.TextStyle(fontSize: 8, color: TemaPdf.muted),
            ),
          ],
        ],
      ),
    );
  }

  static String _textoPagoRecibido(double montoRecibido, double? vuelto) {
    final base = 'Recibido: S/ ${montoRecibido.toStringAsFixed(2)}';
    if (vuelto == null || vuelto <= 0) return base;
    return '$base   |   Vuelto: S/ ${vuelto.toStringAsFixed(2)}';
  }

  static pw.Widget _construirResumenFiscal(
    TotalesFiscalPdf totales,
    int igvPct,
  ) {
    return pw.Expanded(
      flex: 4,
      child: pw.Container(
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          border: pw.Border.all(color: TemaPdf.border, width: 0.8),
          borderRadius: pw.BorderRadius.circular(5),
        ),
        child: pw.Column(
          children: [
            _construirLineaTotal('OP. GRAVADA', totales.opGravada),
            _construirLineaTotal('OP. EXONERADA', totales.opExonerada),
            _construirLineaTotal('OP. INAFECTA', totales.opInafecta),
            _construirLineaTotal('I.G.V. ($igvPct%)', totales.igv),
            _construirFilaTotalPagar(totales.total),
          ],
        ),
      ),
    );
  }

  static pw.Widget _construirLineaTotal(String label, double value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: TemaPdf.border, width: 0.4),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: TemaPdf.muted,
            ),
          ),
          pw.Text(
            'S/ ${value.toStringAsFixed(2)}',
            style: const pw.TextStyle(fontSize: 8.5, color: TemaPdf.ink),
          ),
        ],
      ),
    );
  }

  static pw.Widget _construirFilaTotalPagar(double total) {
    return pw.Container(
      color: TemaPdf.navy,
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'TOTAL A PAGAR',
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
          ),
          pw.Text(
            'S/ ${total.toStringAsFixed(2)}',
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: TemaPdf.gold,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _construirMarcoQr(String qrString) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(4),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: TemaPdf.navy, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.BarcodeWidget(
        barcode: pw.Barcode.qrCode(),
        data: qrString,
        width: 95,
        height: 95,
      ),
    );
  }

  static pw.Widget _construirTextoLegalSunat(
    DocMetaPdf doc,
    EmpresaPdf empresa,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          doc.pieLegal,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: TemaPdf.navy,
          ),
        ),
        pw.SizedBox(height: 4),
        if (!doc.esNotaVenta)
          pw.Text(
            'Consulte la validez de este comprobante en: https://www.sunat.gob.pe',
            style: const pw.TextStyle(fontSize: 8, color: TemaPdf.ink),
          ),
        if (empresa.terminosPdf.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Text(
            empresa.terminosPdf,
            style: const pw.TextStyle(fontSize: 7.5, color: TemaPdf.muted),
            textAlign: pw.TextAlign.justify,
          ),
        ],
      ],
    );
  }
}
