import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show consolidateHttpClientResponseBytes;
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/sunat/generador_qr_sunat.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Generador corporativo de comprobantes PDF A4 conformes a SUNAT para BiPenc.
class ServicioPdf {
  static const PdfColor _navy = PdfColor.fromInt(0xFF001F5B);
  static const PdfColor _gold = PdfColor.fromInt(0xFFC89B3C);
  static const PdfColor _goldSoft = PdfColor.fromInt(0xFFFDF8EC);
  static const PdfColor _bgLight = PdfColor.fromInt(0xFFF8FAFC);
  static const PdfColor _border = PdfColor.fromInt(0xFFCBD5E1);
  static const PdfColor _ink = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _muted = PdfColor.fromInt(0xFF475569);
  static const String _defaultRazonSocial =
      'EXCLUSIVIDADES JEAN CLAUDIO E.I.R.L.';
  static const String _defaultLogoAsset = 'assets/logo/isotipo-leon.png';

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
    final tempDir = await getTemporaryDirectory();
    final safeCorr = correlativo.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final file = File('${tempDir.path}/BIPENC_$safeCorr.pdf');
    await file.writeAsBytes(bytes);
    return file;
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
  }) async {
    final empresa = await _resolveEmpresa(empresaConfigOverride, configNegocio);
    final mappedItems = items.isNotEmpty
        ? _mapItems(items, tasaIgv)
        : await _fetchVentaItemsFallback(
            ventaId: ventaId,
            correlativo: correlativo,
            tasaIgv: tasaIgv,
          );
    final docInfo = _DocMeta.resolve(
      tipo: tipo,
      correlativo: correlativo,
      fechaEmision: fechaEmision,
      estadoSunat: estadoSunat,
      hashCpb: hashCpb,
    );
    final totales = _TotalesFiscal.calcular(
      items: items,
      total: total,
      tasaIgv: tasaIgv,
      subtotalSinIgv: subtotalSinIgv,
      igvValue: igvValue,
      opExonerada: opExonerada,
      opInafecta: opInafecta,
    );
    final logo = await _loadLogo(empresa.logoUrl);
    final qrString = _resolveQrString(
      qrData: qrData,
      empresa: empresa,
      doc: docInfo,
      totales: totales,
      dniRuc: dniRuc,
      hashCpb: hashCpb,
    );

    final pdf = pw.Document(
      title: '${docInfo.tituloOficial} ${docInfo.correlativoFormateado}',
      author: empresa.razonSocial,
    );
    pdf.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        header: (_) => _buildHeader(empresa, logo, docInfo),
        footer: (ctx) => _buildPageFooter(ctx, empresa),
        build: (_) => [
          pw.SizedBox(height: 12),
          _buildClienteMetadata(
            cliente: cliente,
            dniRuc: dniRuc,
            direccionCliente: direccionCliente,
            doc: docInfo,
            metodoPago: metodoPago,
            vendedor: vendedor,
          ),
          pw.SizedBox(height: 12),
          _buildTablaItems(mappedItems),
          pw.SizedBox(height: 12),
          _buildBloqueTotales(
            totales: totales,
            tasaIgv: tasaIgv,
            montoRecibido: montoRecibido,
            vuelto: vuelto,
          ),
          pw.SizedBox(height: 14),
          _buildPieSunat(
            qrString: qrString,
            doc: docInfo,
            hashCpb: hashCpb,
            empresa: empresa,
          ),
        ],
      ),
    );
    return pdf.save();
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
    final empresa = await _resolveEmpresa(null, null);
    final logo = await _loadLogo(empresa.logoUrl);
    final fechaStr = DateFormat('dd/MM/yyyy').format(fecha);
    final pdf = pw.Document(
      title: 'Cierre de Caja $fechaStr',
      author: empresa.razonSocial,
    );

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => _buildCierreBody(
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

    final tempDir = await getTemporaryDirectory();
    final safeDate = fechaStr.replaceAll(RegExp(r'[^0-9]'), '');
    final file = File('${tempDir.path}/BIPENC_CIERRE_$safeDate.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  /// Comparte un archivo PDF generado usando el selector nativo del sistema.
  static Future<void> shareVentaPdf(File file) async {
    await Share.shareXFiles([XFile(file.path)], text: 'Comprobante BiPenc');
  }

  /// Formatea el correlativo SUNAT al estándar `SERIE-00000008`.
  static String formatearCorrelativo(String correlativo) {
    final limpio = correlativo.trim().toUpperCase();
    final idx = limpio.indexOf('-');
    if (idx <= 0 || idx == limpio.length - 1) return limpio;
    final serie = limpio.substring(0, idx).trim();
    final numeroRaw = limpio.substring(idx + 1).trim();
    final numeroInt = int.tryParse(numeroRaw);
    if (numeroInt == null) return '$serie-$numeroRaw';
    return '$serie-${numeroInt.toString().padLeft(8, '0')}';
  }

  /// Convierte un monto en soles a su expresión legal en letras (`SON: ... SOLES`).
  static String convertirMontoALetras(double monto) {
    final seguro = monto < 0 ? 0.0 : monto;
    final redondeado = CalculadorFiscal.redondear(seguro);
    final entero = redondeado.floor();
    final centavos = ((redondeado - entero) * 100).round().clamp(0, 99);
    final textoEntero = _enteroALetras(entero);
    final centavosStr = centavos.toString().padLeft(2, '0');
    return 'SON: $textoEntero CON $centavosStr/100 SOLES';
  }

  static Future<_Empresa> _resolveEmpresa(
    Map<String, dynamic>? overrideMap,
    ConfiguracionNegocio? configNegocio,
  ) async {
    if (overrideMap != null) {
      return _Empresa.fromMap(overrideMap, configNegocio);
    }
    try {
      final cfg = await ServicioDbLocal.getEmpresaConfig();
      return _Empresa.fromMap(cfg, configNegocio);
    } catch (e, st) {
      RegistroApp.warn(
        'Usando configuración de empresa por defecto para PDF',
        tag: 'PDF',
        error: e,
        stackTrace: st,
      );
      return _Empresa.fromMap(null, configNegocio);
    }
  }

  static String _resolveQrString({
    required String? qrData,
    required _Empresa empresa,
    required _DocMeta doc,
    required _TotalesFiscal totales,
    required String? dniRuc,
    required String? hashCpb,
  }) {
    if (qrData != null && qrData.trim().isNotEmpty) return qrData.trim();
    if (doc.esNotaVenta) {
      final fechaIso = DateFormat('yyyy-MM-dd').format(doc.fechaPeru);
      return 'BIPENC|NV|${doc.correlativoFormateado}|'
          '${totales.total.toStringAsFixed(2)}|$fechaIso';
    }
    return _buildSunatQr(
      rucEmisor: empresa.ruc,
      tipoDoc: doc.codigoTipoSunat,
      correlativo: doc.correlativoFormateado,
      total: totales.total,
      igv: totales.igv,
      fechaEmision: doc.fechaPeru,
      hashCpb: hashCpb,
      dniRuc: dniRuc,
    );
  }

  static pw.Widget _buildHeader(
    _Empresa empresa,
    pw.MemoryImage? logo,
    _DocMeta doc,
  ) {
    return pw.Column(
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _buildEmisorBlock(empresa, logo),
            pw.SizedBox(width: 14),
            _buildRecuadroComprobante(empresa.ruc, doc),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Container(height: 2, color: _gold),
      ],
    );
  }

  static pw.Widget _buildEmisorBlock(_Empresa empresa, pw.MemoryImage? logo) {
    return pw.Expanded(
      flex: 6,
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (logo != null)
            pw.Container(
              width: 66,
              height: 66,
              padding: const pw.EdgeInsets.all(4),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                border: pw.Border.all(color: _gold, width: 1.2),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Image(logo, fit: pw.BoxFit.contain),
            ),
          if (logo != null) pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  empresa.razonSocial.toUpperCase(),
                  style: pw.TextStyle(
                    fontSize: 12.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'R.U.C.: ${empresa.ruc}',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  empresa.direccion,
                  style: const pw.TextStyle(fontSize: 8.5, color: _muted),
                ),
                if (empresa.telefono.isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'WhatsApp / Tel.: ${empresa.telefono}',
                    style: const pw.TextStyle(fontSize: 8.5, color: _muted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildRecuadroComprobante(String ruc, _DocMeta doc) {
    return pw.Container(
      width: 195,
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _navy, width: 1.4),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 8),
            child: pw.Text(
              'R.U.C. $ruc',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
          ),
          pw.Container(
            color: _navy,
            padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            child: pw.Text(
              doc.tituloOficial,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.Container(
            color: _goldSoft,
            padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            child: pw.Text(
              'N° ${doc.correlativoFormateado}',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildClienteMetadata({
    required String? cliente,
    required String? dniRuc,
    required String? direccionCliente,
    required _DocMeta doc,
    required String? metodoPago,
    required String vendedor,
  }) {
    final docTrim = (dniRuc ?? '').trim();
    final etiquetaDoc =
        docTrim.length == 11 ? 'R.U.C.' : (docTrim.length == 8 ? 'D.N.I.' : 'DOC.');
    final docValor = docTrim.isEmpty ? '00000000' : docTrim;
    final clienteNombre =
        (cliente == null || cliente.trim().isEmpty)
            ? 'PÚBLICO GENERAL'
            : cliente.trim().toUpperCase();
    final pagoTexto = _formatMetodoPago(metodoPago);

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _bgLight,
        border: pw.Border.all(color: _border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 6,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _metaRow('SEÑOR(ES):', clienteNombre, boldValue: true),
                pw.SizedBox(height: 4),
                _metaRow('$etiquetaDoc:', docValor),
                if (direccionCliente != null &&
                    direccionCliente.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 4),
                  _metaRow('DIRECCIÓN:', direccionCliente.trim().toUpperCase()),
                ],
                pw.SizedBox(height: 4),
                _metaRow('VENDEDOR:', vendedor.toUpperCase()),
              ],
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            flex: 4,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _metaRow('EMISIÓN:', doc.fechaFormateada),
                pw.SizedBox(height: 4),
                _metaRow('MONEDA:', 'SOLES (PEN)'),
                pw.SizedBox(height: 4),
                _metaRow('FORMA PAGO:', pagoTexto),
                pw.SizedBox(height: 6),
                _buildEstadoBadge(doc.badge),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _metaRow(String label, String value,
      {bool boldValue = false}) {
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
              color: _navy,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: boldValue ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: _ink,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildEstadoBadge(_BadgeEstado badge) {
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

  static pw.Widget _buildTablaItems(List<_FilaItem> items) {
    if (items.isEmpty) {
      return pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _border, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Text(
          'Sin ítems registrados en el comprobante.',
          style: const pw.TextStyle(fontSize: 9, color: _muted),
        ),
      );
    }

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        children: [
          _buildTablaHeader(),
          for (int i = 0; i < items.length; i++)
            _buildTablaRow(items[i], shaded: i.isOdd),
        ],
      ),
    );
  }

  static pw.Widget _buildTablaHeader() {
    pw.Text head(String t, {pw.TextAlign align = pw.TextAlign.left}) => pw.Text(
          t,
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        );

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: const pw.BoxDecoration(
        color: _navy,
        border: pw.Border(bottom: pw.BorderSide(color: _gold, width: 1.5)),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(flex: 1, child: head('Cant.', align: pw.TextAlign.center)),
          pw.Expanded(flex: 2, child: head('Unidad', align: pw.TextAlign.center)),
          pw.Expanded(flex: 6, child: head('Descripción')),
          pw.Expanded(
              flex: 2, child: head('V. Unitario', align: pw.TextAlign.right)),
          pw.Expanded(flex: 2, child: head('P. Unit', align: pw.TextAlign.right)),
          pw.Expanded(flex: 2, child: head('Importe', align: pw.TextAlign.right)),
        ],
      ),
    );
  }

  static pw.Widget _buildTablaRow(_FilaItem item, {required bool shaded}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: pw.BoxDecoration(
        color: shaded ? _bgLight : PdfColors.white,
        border: const pw.Border(
          bottom: pw.BorderSide(color: _border, width: 0.4),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 1,
            child: pw.Text(
              item.cant.toString(),
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 8.5, color: _ink),
            ),
          ),
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              item.unidad,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 8, color: _muted),
            ),
          ),
          pw.Expanded(
            flex: 6,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  item.nombre,
                  style: const pw.TextStyle(fontSize: 8.5, color: _ink),
                ),
                if (item.sku.isNotEmpty)
                  pw.Text(
                    'SKU: ${item.sku}',
                    style: const pw.TextStyle(fontSize: 7, color: _muted),
                  ),
              ],
            ),
          ),
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              item.valorUnitario.toStringAsFixed(2),
              textAlign: pw.TextAlign.right,
              style: const pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
          ),
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              item.precioUnitario.toStringAsFixed(2),
              textAlign: pw.TextAlign.right,
              style: const pw.TextStyle(fontSize: 8.5, color: _ink),
            ),
          ),
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              item.importe.toStringAsFixed(2),
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBloqueTotales({
    required _TotalesFiscal totales,
    required double tasaIgv,
    double? montoRecibido,
    double? vuelto,
  }) {
    final igvPct = (tasaIgv * 100).round();
    final enLetras = convertirMontoALetras(totales.total);

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          flex: 6,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: pw.BoxDecoration(
                  color: _goldSoft,
                  border: pw.Border.all(color: _gold, width: 1.0),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Text(
                  enLetras,
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
              ),
              if (montoRecibido != null && montoRecibido > 0) ...[
                pw.SizedBox(height: 6),
                pw.Text(
                  'Recibido: S/ ${montoRecibido.toStringAsFixed(2)}'
                  '${(vuelto != null && vuelto > 0) ? '   |   Vuelto: S/ ${vuelto.toStringAsFixed(2)}' : ''}',
                  style: const pw.TextStyle(fontSize: 8, color: _muted),
                ),
              ],
            ],
          ),
        ),
        pw.SizedBox(width: 14),
        pw.Expanded(
          flex: 4,
          child: pw.Container(
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: _border, width: 0.8),
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Column(
              children: [
                _totalLine('OP. GRAVADA', totales.opGravada),
                _totalLine('OP. EXONERADA', totales.opExonerada),
                _totalLine('OP. INAFECTA', totales.opInafecta),
                _totalLine('I.G.V. ($igvPct%)', totales.igv),
                pw.Container(
                  color: _navy,
                  padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10, vertical: 7),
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
                        'S/ ${totales.total.toStringAsFixed(2)}',
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _totalLine(String label, double value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _border, width: 0.4)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: _muted,
            ),
          ),
          pw.Text(
            'S/ ${value.toStringAsFixed(2)}',
            style: const pw.TextStyle(fontSize: 8.5, color: _ink),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPieSunat({
    required String qrString,
    required _DocMeta doc,
    required String? hashCpb,
    required _Empresa empresa,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _bgLight,
        border: pw.Border.all(color: _border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.all(4),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: _navy, width: 0.8),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: qrString,
              width: 95,
              height: 95,
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  doc.pieLegal,
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                pw.SizedBox(height: 4),
                if (!doc.esNotaVenta) ...[
                  pw.Text(
                    'Consulte la validez de este comprobante en: https://www.sunat.gob.pe',
                    style: const pw.TextStyle(fontSize: 8, color: _ink),
                  ),
                ],
                if (empresa.terminosPdf.isNotEmpty) ...[
                  pw.SizedBox(height: 6),
                  pw.Text(
                    empresa.terminosPdf,
                    style: const pw.TextStyle(fontSize: 7.5, color: _muted),
                    textAlign: pw.TextAlign.justify,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPageFooter(pw.Context ctx, _Empresa empresa) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              empresa.footerText,
              style: const pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
          ),
          pw.Text(
            'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 7.5, color: _muted),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCierreBody({
    required _Empresa empresa,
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
        pw.Row(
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
                    color: _navy,
                  ),
                ),
                pw.Text('R.U.C.: ${empresa.ruc}',
                    style: const pw.TextStyle(fontSize: 9, color: _muted)),
                pw.Text(empresa.direccion,
                    style: const pw.TextStyle(fontSize: 9, color: _muted)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Container(height: 2, color: _gold),
        pw.SizedBox(height: 14),
        pw.Text(
          'RESUMEN DE CIERRE DE CAJA',
          style: pw.TextStyle(
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
            color: _navy,
          ),
        ),
        pw.Text('Fecha: $fechaStr',
            style: const pw.TextStyle(fontSize: 10, color: _muted)),
        pw.SizedBox(height: 12),
        _resumenLine('Cantidad de Ventas', ventas.toString()),
        _resumenLine('Efectivo', 'S/ ${efectivo.toStringAsFixed(2)}'),
        _resumenLine('Yape / Plin', 'S/ ${yapePlin.toStringAsFixed(2)}'),
        pw.Divider(thickness: 0.8, color: _navy),
        _resumenLine('TOTAL RECAUDADO', 'S/ ${total.toStringAsFixed(2)}',
            bold: true),
        pw.SizedBox(height: 18),
        if (empresa.footerText.isNotEmpty)
          pw.Text(empresa.footerText,
              style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
      ],
    );
  }

  static pw.Widget _resumenLine(String label, String value,
      {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: bold ? _navy : _ink,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: bold ? _navy : _ink,
            ),
          ),
        ],
      ),
    );
  }

  static String _buildSunatQr({
    required String rucEmisor,
    required String tipoDoc,
    required String correlativo,
    required double total,
    required double igv,
    required DateTime fechaEmision,
    String? hashCpb,
    String? dniRuc,
  }) {
    final parts = correlativo.split('-');
    final serie = parts.isNotEmpty ? parts.first : 'B001';
    final numero = parts.length > 1 ? parts[1] : correlativo;
    final cleanDoc = (dniRuc ?? '').trim();
    final tipoDocId = cleanDoc.length == 11
        ? '6'
        : (cleanDoc.length == 8 ? '1' : '0');

    return GeneradorQrSunat.construirCadena(
      rucEmisor: rucEmisor,
      tipoComprobante: tipoDoc,
      serie: serie,
      correlativo: numero,
      totalIgv: igv,
      totalVenta: total,
      fechaEmision: fechaEmision,
      tipoDocCliente: tipoDocId,
      numDocCliente: cleanDoc,
      hashDigest: hashCpb,
    );
  }

  static List<_FilaItem> _mapItems(List<ItemCarrito> items, double tasaIgv) {
    return items.map((i) {
      final pUnit = i.precioActual;
      final esGravado = i.afectacionIgv == '10';
      final vUnit = esGravado
          ? CalculadorFiscal.calcularSubtotal(pUnit, tasa: tasaIgv)
          : CalculadorFiscal.redondear(pUnit);
      return _FilaItem(
        cant: i.cantidad,
        unidad: _formatUnidad(i.presentacion.name),
        nombre: i.producto.nombre,
        sku: i.producto.skuCode,
        valorUnitario: vUnit,
        precioUnitario: pUnit,
        importe: i.subtotal,
      );
    }).toList();
  }

  static Future<List<_FilaItem>> _fetchVentaItemsFallback({
    String? ventaId,
    String? correlativo,
    double tasaIgv = 0.18,
  }) async {
    try {
      final res = await ServicioBackend.fetchVentaItemsSimple(
        ventaId: ventaId,
        correlativo: correlativo,
      );
      return res.map((e) {
        final pUnit = ((e['precio_unitario'] ?? 0) as num).toDouble();
        final importe = ((e['subtotal'] ?? 0) as num).toDouble();
        return _FilaItem(
          cant: (e['cantidad'] as num?)?.toInt() ?? 0,
          unidad: _formatUnidad(e['unidad']?.toString()),
          nombre: (e['descripcion'] ?? e['producto_id'] ?? '').toString(),
          sku: (e['sku'] ?? e['producto_id'] ?? '').toString(),
          valorUnitario: CalculadorFiscal.calcularSubtotal(pUnit, tasa: tasaIgv),
          precioUnitario: pUnit,
          importe: importe,
        );
      }).toList();
    } catch (e, st) {
      RegistroApp.warn(
        'Fallback remoto de ítems no disponible para PDF',
        tag: 'PDF',
        error: e,
        stackTrace: st,
      );
      return const [];
    }
  }

  static Future<pw.MemoryImage?> _loadLogo(String? pathOrUrl) async {
    if (pathOrUrl != null && pathOrUrl.trim().isNotEmpty) {
      final custom = await _loadCustomLogo(pathOrUrl.trim());
      if (custom != null) return custom;
    }
    return _loadDefaultAssetLogo();
  }

  static Future<pw.MemoryImage?> _loadCustomLogo(String pathOrUrl) async {
    try {
      if (pathOrUrl.startsWith('http')) {
        final client = HttpClient();
        final request = await client.getUrl(Uri.parse(pathOrUrl));
        final response = await request.close();
        if (response.statusCode == 200) {
          final bytes = await consolidateHttpClientResponseBytes(response);
          return pw.MemoryImage(bytes);
        }
        return null;
      }
      final file = File(pathOrUrl);
      if (await file.exists()) {
        return pw.MemoryImage(await file.readAsBytes());
      }
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo cargar logo personalizado, usando isotipo por defecto',
        tag: 'PDF',
        error: e,
        stackTrace: st,
      );
    }
    return null;
  }

  static Future<pw.MemoryImage?> _loadDefaultAssetLogo() async {
    try {
      final data = await rootBundle.load(_defaultLogoAsset);
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      final localFile = File(_defaultLogoAsset);
      if (await localFile.exists()) {
        try {
          return pw.MemoryImage(await localFile.readAsBytes());
        } catch (e, st) {
          RegistroApp.warn(
            'Error leyendo archivo local de isotipo',
            tag: 'PDF',
            error: e,
            stackTrace: st,
          );
        }
      }
      return null;
    }
  }

  static String _formatUnidad(String? raw) {
    final clean = (raw ?? '').trim().toUpperCase();
    if (clean.isEmpty || clean == 'UNIDAD' || clean == 'UNIDADES') return 'UND';
    return clean.length > 8 ? clean.substring(0, 8) : clean;
  }

  static String _formatMetodoPago(String? metodo) {
    final clean = (metodo ?? '').trim().toUpperCase();
    if (clean.isEmpty) return 'CONTADO';
    return clean.replaceAll('_', ' ');
  }

  static String _enteroALetras(int numero) {
    if (numero == 0) return 'CERO';
    if (numero >= 1000000) {
      final millones = numero ~/ 1000000;
      final resto = numero % 1000000;
      final pref = millones == 1 ? 'UN MILLÓN' : '${_enteroALetras(millones)} MILLONES';
      return resto == 0 ? pref : '$pref ${_enteroALetras(resto)}';
    }
    if (numero >= 1000) {
      final miles = numero ~/ 1000;
      final resto = numero % 1000;
      final pref = miles == 1 ? 'MIL' : '${_menorDeMil(miles)} MIL';
      return resto == 0 ? pref : '$pref ${_menorDeMil(resto)}';
    }
    return _menorDeMil(numero);
  }

  static String _menorDeMil(int n) {
    const centenas = [
      '', 'CIENTO', 'DOSCIENTOS', 'TRESCIENTOS', 'CUATROCIENTOS',
      'QUINIENTOS', 'SEISCIENTOS', 'SETECIENTOS', 'OCHOCIENTOS', 'NOVECIENTOS',
    ];
    if (n == 100) return 'CIEN';
    final c = n ~/ 100;
    final resto = n % 100;
    if (c == 0) return _menorDeCien(resto);
    return resto == 0 ? centenas[c] : '${centenas[c]} ${_menorDeCien(resto)}';
  }

  static String _menorDeCien(int n) {
    const especiales = [
      '', 'UNO', 'DOS', 'TRES', 'CUATRO', 'CINCO', 'SEIS', 'SIETE', 'OCHO',
      'NUEVE', 'DIEZ', 'ONCE', 'DOCE', 'TRECE', 'CATORCE', 'QUINCE',
      'DIECISÉIS', 'DIECISIETE', 'DIECIOCHO', 'DIECINUEVE', 'VEINTE',
      'VEINTIUNO', 'VEINTIDÓS', 'VEINTITRÉS', 'VEINTICUATRO', 'VEINTICINCO',
      'VEINTISÉIS', 'VEINTISIETE', 'VEINTIOCHO', 'VEINTINUEVE',
    ];
    const decenas = [
      '', '', '', 'TREINTA', 'CUARENTA', 'CINCUENTA',
      'SESENTA', 'SETENTA', 'OCHENTA', 'NOVENTA',
    ];
    if (n < 30) return especiales[n];
    final d = n ~/ 10;
    final u = n % 10;
    return u == 0 ? decenas[d] : '${decenas[d]} Y ${especiales[u]}';
  }
}

class _FilaItem {
  final int cant;
  final String unidad;
  final String nombre;
  final String sku;
  final double valorUnitario;
  final double precioUnitario;
  final double importe;

  const _FilaItem({
    required this.cant,
    required this.unidad,
    required this.nombre,
    required this.sku,
    required this.valorUnitario,
    required this.precioUnitario,
    required this.importe,
  });
}

class _TotalesFiscal {
  final double opGravada;
  final double opExonerada;
  final double opInafecta;
  final double igv;
  final double total;

  const _TotalesFiscal({
    required this.opGravada,
    required this.opExonerada,
    required this.opInafecta,
    required this.igv,
    required this.total,
  });

  factory _TotalesFiscal.calcular({
    required List<ItemCarrito> items,
    required double total,
    required double tasaIgv,
    double? subtotalSinIgv,
    double? igvValue,
    double? opExonerada,
    double? opInafecta,
  }) {
    final exo = opExonerada ??
        items
            .where((i) => i.afectacionIgv == '20')
            .fold<double>(0.0, (s, i) => s + i.subtotal);
    final ina = opInafecta ??
        items
            .where((i) => i.afectacionIgv == '30')
            .fold<double>(0.0, (s, i) => s + i.subtotal);
    final baseTotalGravada =
        (total - exo - ina).clamp(0.0, double.infinity).toDouble();
    final desglose = CalculadorFiscal.desglosar(baseTotalGravada, tasa: tasaIgv);

    return _TotalesFiscal(
      opGravada: CalculadorFiscal.redondear(
          subtotalSinIgv ?? desglose.operacionGravada),
      opExonerada: CalculadorFiscal.redondear(exo),
      opInafecta: CalculadorFiscal.redondear(ina),
      igv: CalculadorFiscal.redondear(igvValue ?? desglose.igv),
      total: CalculadorFiscal.redondear(total),
    );
  }
}

class _BadgeEstado {
  final String etiqueta;
  final PdfColor textColor;
  final PdfColor bgColor;

  const _BadgeEstado(this.etiqueta, this.textColor, this.bgColor);

  static const _aceptado = _BadgeEstado(
    'ACEPTADO POR SUNAT',
    PdfColor.fromInt(0xFF15803D),
    PdfColor.fromInt(0xFFDCFCE7),
  );
  static const _pendiente = _BadgeEstado(
    'PENDIENTE SUNAT',
    PdfColor.fromInt(0xFFB45309),
    PdfColor.fromInt(0xFFFEF3C7),
  );
  static const _anulado = _BadgeEstado(
    'ANULADO',
    PdfColor.fromInt(0xFFB91C1C),
    PdfColor.fromInt(0xFFFEE2E2),
  );
  static const _interno = _BadgeEstado(
    'CONTROL INTERNO',
    PdfColor.fromInt(0xFF334155),
    PdfColor.fromInt(0xFFE2E8F0),
  );

  static _BadgeEstado resolve({
    required String? estadoSunat,
    required bool esNotaVenta,
    required String? hashCpb,
  }) {
    final norm = (estadoSunat ?? '').trim().toUpperCase();
    if (norm.contains('ANULAD') || norm.contains('BAJA')) return _anulado;
    if (norm.contains('ACEPTAD') || norm.contains('ENVIAD')) return _aceptado;
    if (norm.contains('PENDIENT') || norm.contains('RECHAZ')) return _pendiente;
    if (esNotaVenta) return _interno;
    return (hashCpb != null && hashCpb.trim().isNotEmpty)
        ? _aceptado
        : _pendiente;
  }
}

class _DocMeta {
  final bool esNotaVenta;
  final bool esFactura;
  final String codigoTipoSunat;
  final String tituloOficial;
  final String correlativoFormateado;
  final DateTime fechaPeru;
  final String fechaFormateada;
  final String pieLegal;
  final _BadgeEstado badge;

  const _DocMeta({
    required this.esNotaVenta,
    required this.esFactura,
    required this.codigoTipoSunat,
    required this.tituloOficial,
    required this.correlativoFormateado,
    required this.fechaPeru,
    required this.fechaFormateada,
    required this.pieLegal,
    required this.badge,
  });

  factory _DocMeta.resolve({
    required String tipo,
    required String correlativo,
    required DateTime? fechaEmision,
    required String? estadoSunat,
    required String? hashCpb,
  }) {
    final upper = tipo.toUpperCase();
    final esNota = upper.contains('NOTA') || upper.contains('TICKET');
    final esFact = !esNota && upper.contains('FACTURA');
    final titulo = esNota
        ? 'NOTA DE VENTA'
        : (esFact ? 'FACTURA ELECTRÓNICA' : 'BOLETA DE VENTA ELECTRÓNICA');
    final pie = esNota
        ? 'Nota de Venta - Documento de control interno sin validez tributaria.'
        : (esFact
            ? 'Representación impresa de la Factura Electrónica.'
            : 'Representación impresa de la Boleta de Venta Electrónica.');
    final rawFecha = fechaEmision ?? DateTime.now();
    final fechaPeru = rawFecha.isUtc
        ? rawFecha.subtract(const Duration(hours: 5))
        : rawFecha;

    return _DocMeta(
      esNotaVenta: esNota,
      esFactura: esFact,
      codigoTipoSunat: esFact ? '01' : '03',
      tituloOficial: titulo,
      correlativoFormateado: ServicioPdf.formatearCorrelativo(correlativo),
      fechaPeru: fechaPeru,
      fechaFormateada: DateFormat('dd/MM/yyyy HH:mm').format(fechaPeru),
      pieLegal: pie,
      badge: _BadgeEstado.resolve(
        estadoSunat: estadoSunat,
        esNotaVenta: esNota,
        hashCpb: hashCpb,
      ),
    );
  }
}

class _Empresa {
  final String? logoUrl;
  final String ruc;
  final String razonSocial;
  final String direccion;
  final String telefono;
  final String footerText;
  final String terminosPdf;

  const _Empresa({
    this.logoUrl,
    required this.ruc,
    required this.razonSocial,
    required this.direccion,
    required this.telefono,
    required this.footerText,
    required this.terminosPdf,
  });

  factory _Empresa.fromMap(
    Map<String, dynamic>? m,
    ConfiguracionNegocio? cfg,
  ) {
    final def = cfg ?? ConfiguracionNegocio.defaultConfig();
    final rawRazon = m?['razon_social']?.toString().trim();
    final razon = (rawRazon != null && rawRazon.isNotEmpty)
        ? rawRazon
        : (cfg != null && cfg.nombre.trim().isNotEmpty
            ? cfg.nombre.trim()
            : ServicioPdf._defaultRazonSocial);
    final rawRuc = m?['ruc']?.toString().trim();
    final rawDir = m?['direccion']?.toString().trim();
    final rawTel = m?['telefono']?.toString().trim();
    final rawFooter =
        (m?['footer_text'] ?? m?['ticket_footer'])?.toString().trim();
    final rawTerminos =
        (m?['terminos_pdf'] ?? m?['pdf_terminos'])?.toString().trim();

    return _Empresa(
      logoUrl: m?['logo_url']?.toString(),
      ruc: (rawRuc != null && rawRuc.isNotEmpty) ? rawRuc : def.ruc,
      razonSocial: razon,
      direccion: (rawDir != null && rawDir.isNotEmpty) ? rawDir : def.direccion,
      telefono: (rawTel != null && rawTel.isNotEmpty) ? rawTel : def.telefono,
      footerText: (rawFooter != null && rawFooter.isNotEmpty)
          ? rawFooter
          : '${def.mensajeDespedida} - BiPenc POS',
      terminosPdf: rawTerminos ?? '',
    );
  }
}
