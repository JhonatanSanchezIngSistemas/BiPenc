import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:bipenc/servicios/pdf/modelos_pdf.dart';
import 'package:bipenc/servicios/pdf/tema_pdf.dart';

/// Constructor de la tabla de ítems para comprobantes PDF A4.
class TablaItemsA4 {
  TablaItemsA4._();

  /// Construye la tabla paginable de ítems o un aviso cuando está vacía.
  static pw.Widget construir(List<FilaItemPdf> items) {
    if (items.isEmpty) return _construirTablaVacia();
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: TemaPdf.border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        children: [
          _construirEncabezado(),
          for (int i = 0; i < items.length; i++)
            _construirFila(items[i], shaded: i.isOdd),
        ],
      ),
    );
  }

  static pw.Widget _construirTablaVacia() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: TemaPdf.border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        'Sin ítems registrados en el comprobante.',
        style: const pw.TextStyle(fontSize: 9, color: TemaPdf.muted),
      ),
    );
  }

  static pw.Widget _construirEncabezado() {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: const pw.BoxDecoration(
        color: TemaPdf.navy,
        border: pw.Border(
          bottom: pw.BorderSide(color: TemaPdf.gold, width: 1.5),
        ),
      ),
      child: pw.Row(
        children: [
          _celdaEncabezado('Cant.', flex: 1, align: pw.TextAlign.center),
          _celdaEncabezado('Unidad', flex: 2, align: pw.TextAlign.center),
          _celdaEncabezado('Descripción', flex: 6),
          _celdaEncabezado('V. Unitario', flex: 2, align: pw.TextAlign.right),
          _celdaEncabezado('P. Unit', flex: 2, align: pw.TextAlign.right),
          _celdaEncabezado('Importe', flex: 2, align: pw.TextAlign.right),
        ],
      ),
    );
  }

  static pw.Widget _celdaEncabezado(
    String texto, {
    required int flex,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Expanded(
      flex: flex,
      child: pw.Text(
        texto,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
      ),
    );
  }

  static pw.Widget _construirFila(FilaItemPdf item, {required bool shaded}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: pw.BoxDecoration(
        color: shaded ? TemaPdf.bgLight : PdfColors.white,
        border: const pw.Border(
          bottom: pw.BorderSide(color: TemaPdf.border, width: 0.4),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _celdaTexto(item.cant.toString(),
              flex: 1, align: pw.TextAlign.center),
          _celdaTexto(item.unidad,
              flex: 2,
              fontSize: 8,
              color: TemaPdf.muted,
              align: pw.TextAlign.center),
          _construirDescripcion(item),
          _celdaTexto(item.valorUnitario.toStringAsFixed(2),
              flex: 2, color: TemaPdf.muted, align: pw.TextAlign.right),
          _celdaTexto(item.precioUnitario.toStringAsFixed(2),
              flex: 2, align: pw.TextAlign.right),
          _celdaTexto(item.importe.toStringAsFixed(2),
              flex: 2, bold: true, align: pw.TextAlign.right),
        ],
      ),
    );
  }

  static pw.Widget _construirDescripcion(FilaItemPdf item) {
    return pw.Expanded(
      flex: 6,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            item.nombre,
            style: const pw.TextStyle(fontSize: 8.5, color: TemaPdf.ink),
          ),
          if (item.sku.isNotEmpty)
            pw.Text(
              'SKU: ${item.sku}',
              style: const pw.TextStyle(fontSize: 7, color: TemaPdf.muted),
            ),
        ],
      ),
    );
  }

  static pw.Widget _celdaTexto(
    String texto, {
    required int flex,
    double fontSize = 8.5,
    PdfColor color = TemaPdf.ink,
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Expanded(
      flex: flex,
      child: pw.Text(
        texto,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color,
        ),
      ),
    );
  }
}
