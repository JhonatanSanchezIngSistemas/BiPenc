import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';

import '../../../utilidades/registro_app.dart';
import '../logica/boleta_acciones_servicio.dart';
import '../logica/boleta_nv_edicion_helper.dart';
import '../logica/boletas_consulta_helper.dart';
import 'coordinador_anulacion_boleta.dart';
import 'dialogos_boleta.dart';

/// Nivel visual de los avisos tipo SnackBar mostrados al usuario.
enum TipoAvisoBoleta {
  /// Aviso informativo sin color semántico especial.
  neutro,

  /// Aviso de operación completada con éxito.
  exito,

  /// Aviso de advertencia o acción pendiente.
  advertencia,

  /// Aviso de error o permiso denegado.
  error,
}

/// Orquesta los flujos interactivos de impresión, PDF, SUNAT, anulación y edición de NV.
abstract final class CoordinadorAccionesBoleta {
  /// Muestra un SnackBar adaptado a tema claro y oscuro si el [context] sigue montado.
  static void mostrarAviso(
    BuildContext context,
    String mensaje, {
    TipoAvisoBoleta tipo = TipoAvisoBoleta.neutro,
    Duration duration = const Duration(seconds: 4),
  }) {
    if (!context.mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color? fondo = switch (tipo) {
      TipoAvisoBoleta.exito =>
        isDark ? const Color(0xFF15803D) : TokensColor.exito,
      TipoAvisoBoleta.advertencia =>
        isDark ? const Color(0xFFB45309) : TokensColor.advertencia,
      TipoAvisoBoleta.error =>
        isDark ? const Color(0xFFB91C1C) : TokensColor.error,
      TipoAvisoBoleta.neutro => null,
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: fondo,
        duration: duration,
      ),
    );
  }

  /// Ejecuta la reimpresión del comprobante validando estado anulado y aprobación.
  static Future<void> reimprimir(
    BuildContext context, {
    required Map<String, dynamic> row,
    required Map<String, Map<String, dynamic>> sunatMap,
  }) async {
    const msgAnulada =
        'La boleta está anulada. No se puede reimprimir como válida.';
    if (!_validarPermitidoImprimir(
      context,
      row,
      sunatMap,
      mensajeAnulada: msgAnulada,
    )) {
      return;
    }
    final ok = await BoletaAccionesServicio.reimprimir(
      row: row,
      sunatMap: sunatMap,
    );
    if (!context.mounted) return;
    mostrarAviso(
      context,
      ok ? 'Reimpresión enviada' : 'No se pudo imprimir ahora, quedó en cola',
      tipo: ok ? TipoAvisoBoleta.exito : TipoAvisoBoleta.advertencia,
    );
  }

  /// Abre la vista previa en texto monoespaciado del ticket asociado a [row].
  static Future<void> previsualizarTicket(
    BuildContext context, {
    required Map<String, dynamic> row,
    required Map<String, Map<String, dynamic>> sunatMap,
  }) async {
    final text = await BoletaAccionesServicio.renderizarPreviewTicket(
      row: row,
      sunatMap: sunatMap,
    );
    if (!context.mounted) return;
    await DialogosBoleta.mostrarPreviewTicket(context, text);
  }

  /// Muestra el selector de formato (A4 / 58mm), genera y comparte el PDF.
  static Future<void> abrirOpcionesPdf(
    BuildContext context, {
    required Map<String, dynamic> row,
    required Map<String, Map<String, dynamic>> sunatMap,
  }) async {
    if (!_validarPermitidoImprimir(
      context,
      row,
      sunatMap,
      mensajeAnulada: 'La boleta está anulada.',
    )) {
      return;
    }
    final opcion = await DialogosBoleta.mostrarOpcionesPdf(context);
    if (opcion == null || !context.mounted) return;
    final esA4 = opcion == 'a4';
    final formato = esA4
        ? PdfPageFormat.a4
        : const PdfPageFormat(
            58 * PdfPageFormat.mm,
            220 * PdfPageFormat.mm,
            marginAll: 5 * PdfPageFormat.mm,
          );
    await BoletaAccionesServicio.exportarYCompartirPdf(
      row: row,
      sunatMap: sunatMap,
      pageFormat: formato,
    );
    if (!context.mounted) return;
    mostrarAviso(context, 'PDF generado en formato ${esA4 ? 'A4' : '58mm'}');
  }

  /// Envía o verifica un comprobante en SUNAT y notifica el nuevo estado mediante [onEstadoActualizado].
  static Future<void> enviarASunat(
    BuildContext context, {
    required Map<String, dynamic> row,
    required void Function(String correlativo, Map<String, dynamic> estado)
        onEstadoActualizado,
  }) async {
    final correlativo = (row['correlativo'] ?? '').toString().trim();
    if (correlativo.isEmpty) return;
    mostrarAviso(context, 'Enviando $correlativo a SUNAT...');
    try {
      final res = await BoletaAccionesServicio.enviarASunat(correlativo);
      if (!context.mounted) return;
      final aceptado = res.estadoSunat.toLowerCase() == 'aceptado';
      onEstadoActualizado(correlativo, {
        'correlativo': correlativo,
        'estado_sunat': res.estadoSunat,
        'sunat_hash': res.sunatHash,
        'sunat_qr_string': res.qrString,
      });
      mostrarAviso(
        context,
        'SUNAT (${res.estadoSunat.toUpperCase()}): '
        '${res.sunatDescription ?? correlativo}',
        tipo: aceptado ? TipoAvisoBoleta.exito : TipoAvisoBoleta.advertencia,
      );
    } catch (e, st) {
      RegistroApp.error(
        'Error enviando comprobante $correlativo a SUNAT',
        tag: 'BOLETAS',
        error: e,
        stackTrace: st,
      );
      if (!context.mounted) return;
      mostrarAviso(
        context,
        'Error SUNAT ($correlativo): $e',
        tipo: TipoAvisoBoleta.error,
      );
    }
  }

  /// Ejecuta el flujo de anulación local/nube o Comunicación de Baja (RA) en SUNAT.
  static Future<void> anularBoleta(
    BuildContext context, {
    required Map<String, dynamic> row,
    required Map<String, Map<String, dynamic>> sunatMap,
    required Future<void> Function() onRecargarHistorial,
    required Future<void> Function() onRecargarBajas,
  }) {
    return CoordinadorAnulacionBoleta.anular(
      context,
      row: row,
      sunatMap: sunatMap,
      onRecargarHistorial: onRecargarHistorial,
      onRecargarBajas: onRecargarBajas,
    );
  }

  /// Reabre una Nota de Venta en Caja tras confirmar y anular la versión previa.
  static Future<void> editarNotaVentaEnCaja(
    BuildContext context, {
    required Map<String, dynamic> row,
  }) async {
    final correlativo = (row['correlativo'] ?? '').toString().trim();
    RegistroApp.info('Editar NV en Caja: $correlativo', tag: 'UX_ACCION');
    final confirmar = await DialogosBoleta.mostrarConfirmacionEdicionNv(
      context,
      correlativo: correlativo,
      rawId: row['id'],
    );
    if (!confirmar || !context.mounted) return;
    final items = await BoletaNvEdicionHelper.reconstruirItemsParaCaja(row);
    if (!context.mounted) return;
    if (items.isEmpty) {
      mostrarAviso(
        context,
        'No se encontraron productos en esta nota de venta',
        tipo: TipoAvisoBoleta.advertencia,
      );
      return;
    }
    final anuladaOk =
        await BoletaNvEdicionHelper.anularNvParaEdicion(row, correlativo);
    if (!context.mounted) return;
    if (!anuladaOk) {
      mostrarAviso(
        context,
        'No se pudo anular la nota de venta localmente',
        tipo: TipoAvisoBoleta.error,
      );
      return;
    }
    BoletaNvEdicionHelper.cargarItemsYIrACaja(context, row, items);
  }

  static bool _validarPermitidoImprimir(
    BuildContext context,
    Map<String, dynamic> row,
    Map<String, Map<String, dynamic>> sunatMap, {
    required String mensajeAnulada,
  }) {
    if ((row['anulado'] ?? 0) == 1) {
      mostrarAviso(context, mensajeAnulada, tipo: TipoAvisoBoleta.advertencia);
      return false;
    }
    if (BoletasConsultaHelper.esPendienteAprobacion(row, sunatMap)) {
      RegistroApp.info(
        'Bloqueo impresión/PDF: pendiente de aprobación Admin',
        tag: 'UX_ACCION',
      );
      mostrarAviso(
        context,
        'Esperando aprobación del Administrador antes de emitir e imprimir.',
        tipo: TipoAvisoBoleta.advertencia,
      );
      return false;
    }
    return true;
  }
}
