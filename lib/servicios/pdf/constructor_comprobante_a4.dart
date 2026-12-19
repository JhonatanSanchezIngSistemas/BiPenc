import 'dart:typed_data';
import 'package:pdf/widgets.dart' as pw;
import 'package:bipenc/servicios/pdf/cargador_recursos_pdf.dart';
import 'package:bipenc/servicios/pdf/formateador_pdf.dart';
import 'package:bipenc/servicios/pdf/modelos_pdf.dart';
import 'package:bipenc/servicios/pdf/secciones_comprobante_a4.dart';
import 'package:bipenc/servicios/pdf/tabla_items_a4.dart';
import 'package:bipenc/servicios/pdf/totales_pie_a4.dart';

/// Constructor del documento PDF A4 para Factura, Boleta o Nota de Venta.
class ConstructorComprobanteA4 {
  ConstructorComprobanteA4._();

  /// Resuelve recursos y genera los bytes del comprobante PDF A4.
  static Future<Uint8List> construirBytes(DatosComprobantePdf datos) async {
    final empresa = await CargadorRecursosPdf.resolverEmpresa(
      datos.empresaConfigOverride,
      datos.configNegocio,
    );
    final items = await _resolverItems(datos);
    final docInfo = _resolverDocMeta(datos);
    final totales = _resolverTotales(datos);
    final logo = await CargadorRecursosPdf.cargarLogo(empresa.logoUrl);
    final qrString = _resolverQr(datos, empresa, docInfo, totales);
    final pdf = _construirDocumento(
      datos: datos,
      empresa: empresa,
      logo: logo,
      docInfo: docInfo,
      items: items,
      totales: totales,
      qrString: qrString,
    );
    return pdf.save();
  }

  static Future<List<FilaItemPdf>> _resolverItems(DatosComprobantePdf datos) {
    if (datos.items.isNotEmpty) {
      return Future.value(
        CargadorRecursosPdf.mapearItems(datos.items, datos.tasaIgv),
      );
    }
    return CargadorRecursosPdf.obtenerItemsFallback(
      ventaId: datos.ventaId,
      correlativo: datos.correlativo,
      tasaIgv: datos.tasaIgv,
    );
  }

  static DocMetaPdf _resolverDocMeta(DatosComprobantePdf datos) {
    return DocMetaPdf.resolve(
      tipo: datos.tipo,
      correlativo: datos.correlativo,
      fechaEmision: datos.fechaEmision,
      estadoSunat: datos.estadoSunat,
      hashCpb: datos.hashCpb,
    );
  }

  static TotalesFiscalPdf _resolverTotales(DatosComprobantePdf datos) {
    return TotalesFiscalPdf.calcular(
      items: datos.items,
      total: datos.total,
      tasaIgv: datos.tasaIgv,
      subtotalSinIgv: datos.subtotalSinIgv,
      igvValue: datos.igvValue,
      opExonerada: datos.opExonerada,
      opInafecta: datos.opInafecta,
    );
  }

  static String _resolverQr(
    DatosComprobantePdf datos,
    EmpresaPdf empresa,
    DocMetaPdf docInfo,
    TotalesFiscalPdf totales,
  ) {
    return FormateadorPdf.resolverCadenaQr(
      qrData: datos.qrData,
      esNotaVenta: docInfo.esNotaVenta,
      rucEmisor: empresa.ruc,
      codigoTipoSunat: docInfo.codigoTipoSunat,
      correlativoFormateado: docInfo.correlativoFormateado,
      total: totales.total,
      igv: totales.igv,
      fechaPeru: docInfo.fechaPeru,
      dniRuc: datos.dniRuc,
      hashCpb: datos.hashCpb,
    );
  }

  static pw.Document _construirDocumento({
    required DatosComprobantePdf datos,
    required EmpresaPdf empresa,
    required pw.MemoryImage? logo,
    required DocMetaPdf docInfo,
    required List<FilaItemPdf> items,
    required TotalesFiscalPdf totales,
    required String qrString,
  }) {
    final pdf = pw.Document(
      title: '${docInfo.tituloOficial} ${docInfo.correlativoFormateado}',
      author: empresa.razonSocial,
    );
    pdf.addPage(
      pw.MultiPage(
        pageFormat: datos.pageFormat,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        header: (_) =>
            SeccionesComprobanteA4.construirEncabezado(empresa, logo, docInfo),
        footer: (ctx) => SeccionesComprobanteA4.construirPiePagina(ctx, empresa),
        build: (_) => _construirCuerpo(datos, empresa, docInfo, items, totales, qrString),
      ),
    );
    return pdf;
  }

  static List<pw.Widget> _construirCuerpo(
    DatosComprobantePdf datos,
    EmpresaPdf empresa,
    DocMetaPdf docInfo,
    List<FilaItemPdf> items,
    TotalesFiscalPdf totales,
    String qrString,
  ) {
    return [
      pw.SizedBox(height: 12),
      SeccionesComprobanteA4.construirMetadatosCliente(
        cliente: datos.cliente,
        dniRuc: datos.dniRuc,
        direccionCliente: datos.direccionCliente,
        doc: docInfo,
        metodoPago: datos.metodoPago,
        vendedor: datos.vendedor,
      ),
      pw.SizedBox(height: 12),
      TablaItemsA4.construir(items),
      pw.SizedBox(height: 12),
      TotalesPieA4.construirBloqueTotales(
        totales: totales,
        tasaIgv: datos.tasaIgv,
        montoRecibido: datos.montoRecibido,
        vuelto: datos.vuelto,
      ),
      pw.SizedBox(height: 14),
      TotalesPieA4.construirPieSunat(
        qrString: qrString,
        doc: docInfo,
        empresa: empresa,
      ),
    ];
  }
}
