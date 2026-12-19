import 'dart:async';
import 'dart:io';

import 'package:pdf/pdf.dart';

import '../../../datos/modelos/venta.dart';
import '../../../servicios/servicio_backend.dart';
import '../../../servicios/servicio_db_local.dart';
import '../../../servicios/servicio_impresion.dart';
import '../../../servicios/servicio_pdf.dart';
import '../../../servicios/sunat/servicio_sunat.dart';
import 'boleta_venta_mapper.dart';

/// Operaciones de impresión, PDF, vista previa, SUNAT y anulación de boletas.
abstract final class BoletaAccionesServicio {
  /// Reimprime el comprobante [row] y registra el evento de auditoría `REIMPRESION`.
  static Future<bool> reimprimir({
    required Map<String, dynamic> row,
    required Map<String, Map<String, dynamic>> sunatMap,
  }) async {
    final venta = await BoletaVentaMapper.mapearDesdeFila(
      row,
      sunatMap: sunatMap,
    );
    final ok = await ServicioImpresion().imprimirComprobante(venta);
    final alias = await ServicioImpresion.obtenerAliasVendedor();
    unawaited(
      ServicioDbLocal.logAudit(
        accion: 'REIMPRESION',
        usuario: alias,
        detalle: 'Venta ${venta.id} ok=$ok',
      ),
    );
    return ok;
  }

  /// Genera y comparte el PDF de la venta [row] en el formato [pageFormat].
  static Future<void> exportarYCompartirPdf({
    required Map<String, dynamic> row,
    required Map<String, Map<String, dynamic>> sunatMap,
    required PdfPageFormat pageFormat,
  }) async {
    final venta = await BoletaVentaMapper.mapearDesdeFila(
      row,
      sunatMap: sunatMap,
    );
    final vendedor = await _resolverVendedor(row);
    final corrFinal =
        venta.correlativo?.isNotEmpty == true ? venta.correlativo! : venta.id;
    final sunatInfo = sunatMap[corrFinal.trim()];
    final File pdf = await ServicioPdf.generateVentaPdf(
      items: venta.items,
      total: venta.total,
      vendedor: vendedor,
      correlativo: corrFinal,
      cliente: venta.nombreCliente,
      dniRuc: venta.documentoCliente,
      tipo: _etiquetaTipoPdf(venta.tipoComprobante),
      metodoPago: venta.metodoPago.name,
      montoRecibido: venta.montoRecibido,
      vuelto: venta.vuelto,
      subtotalSinIgv: venta.operacionGravada,
      igvValue: venta.igv,
      hashCpb: venta.hashCpb,
      qrData: sunatInfo?['sunat_qr_string']?.toString(),
      pageFormat: pageFormat,
    );
    await ServicioPdf.shareVentaPdf(pdf);
  }

  /// Construye el texto en formato ticket para la vista previa de [row].
  static Future<String> renderizarPreviewTicket({
    required Map<String, dynamic> row,
    required Map<String, Map<String, dynamic>> sunatMap,
  }) async {
    final venta = await BoletaVentaMapper.mapearDesdeFila(
      row,
      sunatMap: sunatMap,
    );
    final vendedor = await ServicioImpresion.obtenerAliasVendedor();
    return ServicioImpresion.renderTicketPreview(
      items: venta.items,
      total: venta.total,
      serie: venta.correlativo?.split('-').first ?? 'B001',
      correlativo: venta.correlativo,
      cliente: venta.nombreCliente,
      dniRuc: venta.documentoCliente,
      tipo: venta.tipoComprobante == TipoComprobante.factura
          ? 'FACTURA ELECTRÓNICA'
          : 'BOLETA ELECTRÓNICA',
      vendedor: vendedor,
      metodoPago: venta.metodoPago.name,
      montoRecibido: venta.montoRecibido,
      vuelto: venta.vuelto,
      subtotalSinIgv: venta.operacionGravada,
      igvValue: venta.igv,
      fechaVenta: venta.fecha,
    );
  }

  /// Envía o verifica el comprobante pendiente [correlativo] en SUNAT.
  static Future<ResultadoEmisionSunat> enviarASunat(String correlativo) {
    return ServicioSunat().emitirPendientePorCorrelativo(correlativo);
  }

  /// Anula una venta localmente, intenta sincronizar con nube y registra auditoría.
  static Future<({bool localOk, bool cloudOk})> anularLocalYNube({
    required int ventaId,
    required String correlativo,
    required String motivo,
  }) async {
    final alias = await ServicioBackend.obtenerAliasVendedorActual();
    final localOk = await ServicioDbLocal.anularVentaLocal(
      ventaId: ventaId,
      motivo: motivo,
      aliasUsuario: alias,
    );
    if (!localOk) return (localOk: false, cloudOk: false);

    final cloudOk = correlativo.isNotEmpty
        ? await ServicioBackend.anularVentaEnNube(
            correlativo: correlativo,
            motivo: motivo,
            aliasUsuario: alias,
          )
        : false;
    await ServicioDbLocal.logAudit(
      accion: 'ANULAR_BOLETA',
      usuario: alias,
      detalle: 'ID=$ventaId correlativo=$correlativo motivo=$motivo',
    );
    return (localOk: true, cloudOk: cloudOk);
  }

  /// Comunica la baja oficial (RA) ante SUNAT y sincroniza la anulación al tener éxito.
  static Future<ResultadoBajaSunat> ejecutarBajaSunatOficial({
    required int? ventaId,
    required String correlativo,
    required String motivo,
  }) async {
    final res = await ServicioSunat().comunicarBajaSunat(
      correlativo: correlativo,
      motivo: motivo,
    );
    if (!res.ok) return res;

    final alias = await ServicioBackend.obtenerAliasVendedorActual();
    if (ventaId != null) {
      await ServicioDbLocal.anularVentaLocal(
        ventaId: ventaId,
        motivo: motivo,
        aliasUsuario: alias,
      );
    }
    await ServicioBackend.anularVentaEnNube(
      correlativo: correlativo,
      motivo: motivo,
      aliasUsuario: alias,
    );
    await ServicioDbLocal.logAudit(
      accion: 'COMUNICAR_BAJA_SUNAT',
      usuario: alias,
      detalle:
          'correlativo=$correlativo ra=${res.identificadorRa} ticket=${res.ticket} estado=${res.estadoSunat}',
    );
    return res;
  }

  /// Consulta el estado actualizado del ticket de una baja SUNAT (RA).
  static Future<ResultadoBajaSunat> consultarTicketBaja(String bajaId) {
    return ServicioSunat().consultarEstadoBajaSunat(bajaId: bajaId);
  }

  static Future<String> _resolverVendedor(Map<String, dynamic> row) async {
    final aliasRow = row['alias_vendedor']?.toString().trim() ?? '';
    if (aliasRow.isNotEmpty) return aliasRow;
    return ServicioImpresion.obtenerAliasVendedor();
  }

  static String _etiquetaTipoPdf(TipoComprobante tipo) {
    if (tipo == TipoComprobante.notaVenta) return 'NOTA DE VENTA';
    if (tipo == TipoComprobante.factura) return 'FACTURA ELECTRÓNICA';
    return 'BOLETA ELECTRÓNICA';
  }
}
