import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:bipenc/servicios/pdf/formateador_pdf.dart';
import 'package:bipenc/servicios/pdf/modelos_pdf.dart';
import 'package:bipenc/servicios/pdf/tema_pdf.dart';

/// Secciones reutilizables de cabecera, metadatos de cliente y pie A4.
class SeccionesComprobanteA4 {
  SeccionesComprobanteA4._();

  /// Construye el encabezado corporativo con emisor y recuadro tributario.
  static pw.Widget construirEncabezado(
    EmpresaPdf empresa,
    pw.MemoryImage? logo,
    DocMetaPdf doc,
  ) {
    return pw.Column(
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _construirBloqueEmisor(empresa, logo),
            pw.SizedBox(width: 14),
            _construirRecuadroComprobante(empresa.ruc, doc),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Container(height: 2, color: TemaPdf.gold),
      ],
    );
  }

  /// Construye el bloque con datos del cliente, emisión, pago y badge SUNAT.
  static pw.Widget construirMetadatosCliente({
    required String? cliente,
    required String? dniRuc,
    required String? direccionCliente,
    required DocMetaPdf doc,
    required String? metodoPago,
    required String vendedor,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: TemaPdf.bgLight,
        border: pw.Border.all(color: TemaPdf.border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _construirColumnaCliente(
            cliente: cliente,
            dniRuc: dniRuc,
            direccionCliente: direccionCliente,
            vendedor: vendedor,
          ),
          pw.SizedBox(width: 12),
          _construirColumnaDocumento(doc: doc, metodoPago: metodoPago),
        ],
      ),
    );
  }

  /// Construye el pie de página con mensaje corporativo y numeración.
  static pw.Widget construirPiePagina(pw.Context ctx, EmpresaPdf empresa) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: TemaPdf.border, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              empresa.footerText,
              style: const pw.TextStyle(fontSize: 7.5, color: TemaPdf.muted),
            ),
          ),
          pw.Text(
            'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 7.5, color: TemaPdf.muted),
          ),
        ],
      ),
    );
  }

  static pw.Widget _construirBloqueEmisor(
    EmpresaPdf empresa,
    pw.MemoryImage? logo,
  ) {
    return pw.Expanded(
      flex: 6,
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (logo != null) ...[
            _construirMarcoLogo(logo),
            pw.SizedBox(width: 10),
          ],
          pw.Expanded(child: _construirDatosEmisor(empresa)),
        ],
      ),
    );
  }

  static pw.Widget _construirMarcoLogo(pw.MemoryImage logo) {
    return pw.Container(
      width: 66,
      height: 66,
      padding: const pw.EdgeInsets.all(4),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: TemaPdf.gold, width: 1.2),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Image(logo, fit: pw.BoxFit.contain),
    );
  }

  static pw.Widget _construirDatosEmisor(EmpresaPdf empresa) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          empresa.razonSocial.toUpperCase(),
          style: pw.TextStyle(
            fontSize: 12.5,
            fontWeight: pw.FontWeight.bold,
            color: TemaPdf.navy,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          'R.U.C.: ${empresa.ruc}',
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: TemaPdf.ink,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          empresa.direccion,
          style: const pw.TextStyle(fontSize: 8.5, color: TemaPdf.muted),
        ),
        if (empresa.telefono.isNotEmpty) ...[
          pw.SizedBox(height: 2),
          pw.Text(
            'WhatsApp / Tel.: ${empresa.telefono}',
            style: const pw.TextStyle(fontSize: 8.5, color: TemaPdf.muted),
          ),
        ],
      ],
    );
  }

  static pw.Widget _construirRecuadroComprobante(String ruc, DocMetaPdf doc) {
    return pw.Container(
      width: 195,
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: TemaPdf.navy, width: 1.4),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _construirFranjaRecuadro(
            texto: 'R.U.C. $ruc',
            fontSize: 10,
            textColor: TemaPdf.navy,
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 8),
          ),
          _construirFranjaRecuadro(
            texto: doc.tituloOficial,
            fontSize: 9.5,
            textColor: PdfColors.white,
            bgColor: TemaPdf.navy,
            padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          ),
          _construirFranjaRecuadro(
            texto: 'N° ${doc.correlativoFormateado}',
            fontSize: 10.5,
            textColor: TemaPdf.navy,
            bgColor: TemaPdf.goldSoft,
            padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          ),
        ],
      ),
    );
  }

  static pw.Widget _construirFranjaRecuadro({
    required String texto,
    required double fontSize,
    required PdfColor textColor,
    required pw.EdgeInsets padding,
    PdfColor? bgColor,
  }) {
    return pw.Container(
      color: bgColor,
      padding: padding,
      child: pw.Text(
        texto,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: pw.FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  static pw.Widget _construirColumnaCliente({
    required String? cliente,
    required String? dniRuc,
    required String? direccionCliente,
    required String vendedor,
  }) {
    final docTrim = (dniRuc ?? '').trim();
    final etiquetaDoc = docTrim.length == 11
        ? 'R.U.C.'
        : (docTrim.length == 8 ? 'D.N.I.' : 'DOC.');
    final docValor = docTrim.isEmpty ? '00000000' : docTrim;
    final clienteNombre = (cliente == null || cliente.trim().isEmpty)
        ? 'PÚBLICO GENERAL'
        : cliente.trim().toUpperCase();

    return pw.Expanded(
      flex: 6,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _construirFilaMeta('SEÑOR(ES):', clienteNombre, boldValue: true),
          pw.SizedBox(height: 4),
          _construirFilaMeta('$etiquetaDoc:', docValor),
          if (direccionCliente != null &&
              direccionCliente.trim().isNotEmpty) ...[
            pw.SizedBox(height: 4),
            _construirFilaMeta(
              'DIRECCIÓN:',
              direccionCliente.trim().toUpperCase(),
            ),
          ],
          pw.SizedBox(height: 4),
          _construirFilaMeta('VENDEDOR:', vendedor.toUpperCase()),
        ],
      ),
    );
  }

  static pw.Widget _construirColumnaDocumento({
    required DocMetaPdf doc,
    required String? metodoPago,
  }) {
    final pagoTexto = FormateadorPdf.formatearMetodoPago(metodoPago);
    return pw.Expanded(
      flex: 4,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _construirFilaMeta('EMISIÓN:', doc.fechaFormateada),
          pw.SizedBox(height: 4),
          _construirFilaMeta('MONEDA:', 'SOLES (PEN)'),
          pw.SizedBox(height: 4),
          _construirFilaMeta('FORMA PAGO:', pagoTexto),
          pw.SizedBox(height: 6),
          _construirBadgeEstado(doc.badge),
        ],
      ),
    );
  }

  static pw.Widget _construirFilaMeta(
    String label,
    String value, {
    bool boldValue = false,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 68,
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: TemaPdf.navy,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: boldValue ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: TemaPdf.ink,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _construirBadgeEstado(BadgeEstadoPdf badge) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: pw.BoxDecoration(
        color: badge.bgColor,
        border: pw.Border.all(color: badge.textColor, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        badge.etiqueta,
        style: pw.TextStyle(
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
          color: badge.textColor,
        ),
      ),
    );
  }
}
