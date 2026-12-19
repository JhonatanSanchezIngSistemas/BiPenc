import 'package:flutter/material.dart';

import '../../../servicios/servicio_sesion.dart';
import '../logica/boleta_acciones_servicio.dart';
import 'coordinador_acciones_boleta.dart';
import 'dialogos_boleta.dart';

/// Orquesta los flujos de anulación local/nube y Comunicación de Baja SUNAT (RA).
abstract final class CoordinadorAnulacionBoleta {
  /// Valida permisos y ejecuta el flujo de anulación o Comunicación de Baja (RA).
  static Future<void> anular(
    BuildContext context, {
    required Map<String, dynamic> row,
    required Map<String, Map<String, dynamic>> sunatMap,
    required Future<void> Function() onRecargarHistorial,
    required Future<void> Function() onRecargarBajas,
  }) async {
    if (!ServicioSesion().puedeAnularVentas) {
      CoordinadorAccionesBoleta.mostrarAviso(
        context,
        'Acceso restringido: No tienes permiso para anular comprobantes.',
        tipo: TipoAvisoBoleta.error,
      );
      return;
    }
    if ((row['anulado'] ?? 0) == 1) {
      CoordinadorAccionesBoleta.mostrarAviso(
        context,
        'Este comprobante ya está anulado',
      );
      return;
    }
    final correlativo = (row['correlativo'] ?? '').toString().trim();
    final estadoSunat =
        (sunatMap[correlativo]?['estado_sunat'] ?? '').toString().toLowerCase();
    final puedeComunicarBaja = correlativo.toUpperCase().startsWith('F') &&
        estadoSunat == 'aceptado' &&
        ServicioSesion().rol == RolesApp.admin;
    final ventaId = row['id'] as int?;
    if (ventaId == null && !puedeComunicarBaja) return;

    final decision = await DialogosBoleta.mostrarAnulacion(
      context,
      correlativo: correlativo,
      puedeComunicarBaja: puedeComunicarBaja,
    );
    if (decision == null || !context.mounted) return;
    if (decision.motivo.isEmpty) {
      CoordinadorAccionesBoleta.mostrarAviso(
        context,
        'Debes ingresar un motivo de anulación',
      );
      return;
    }
    if (decision.enviarBajaSunat) {
      await _procesarBajaSunat(
        context,
        ventaId: ventaId,
        correlativo: correlativo,
        motivo: decision.motivo,
        onRecargarHistorial: onRecargarHistorial,
        onRecargarBajas: onRecargarBajas,
      );
      return;
    }
    if (ventaId == null) return;
    await _procesarAnulacionLocalYNube(
      context,
      ventaId: ventaId,
      correlativo: correlativo,
      motivo: decision.motivo,
      onRecargarHistorial: onRecargarHistorial,
    );
  }

  static Future<void> _procesarBajaSunat(
    BuildContext context, {
    required int? ventaId,
    required String correlativo,
    required String motivo,
    required Future<void> Function() onRecargarHistorial,
    required Future<void> Function() onRecargarBajas,
  }) async {
    if (motivo.length < 5) {
      CoordinadorAccionesBoleta.mostrarAviso(
        context,
        'El motivo para baja SUNAT debe tener al menos 5 caracteres.',
        tipo: TipoAvisoBoleta.advertencia,
      );
      return;
    }
    CoordinadorAccionesBoleta.mostrarAviso(
      context,
      'Comunicando baja oficial RA de $correlativo a SUNAT...',
      duration: const Duration(seconds: 2),
    );
    final res = await BoletaAccionesServicio.ejecutarBajaSunatOficial(
      ventaId: ventaId,
      correlativo: correlativo,
      motivo: motivo,
    );
    if (!context.mounted) return;
    if (!res.ok) {
      CoordinadorAccionesBoleta.mostrarAviso(
        context,
        res.error ?? res.descripcion ?? 'No se pudo comunicar la baja a SUNAT.',
        tipo: TipoAvisoBoleta.error,
      );
      return;
    }
    await Future.wait([onRecargarHistorial(), onRecargarBajas()]);
    if (!context.mounted) return;
    await DialogosBoleta.mostrarResultadoBajaSunat(
      context,
      correlativo: correlativo,
      resultado: res,
    );
  }

  static Future<void> _procesarAnulacionLocalYNube(
    BuildContext context, {
    required int ventaId,
    required String correlativo,
    required String motivo,
    required Future<void> Function() onRecargarHistorial,
  }) async {
    final res = await BoletaAccionesServicio.anularLocalYNube(
      ventaId: ventaId,
      correlativo: correlativo,
      motivo: motivo,
    );
    if (!context.mounted) return;
    if (!res.localOk) {
      CoordinadorAccionesBoleta.mostrarAviso(
        context,
        'No se pudo anular localmente',
        tipo: TipoAvisoBoleta.error,
      );
      return;
    }
    await onRecargarHistorial();
    if (!context.mounted) return;
    CoordinadorAccionesBoleta.mostrarAviso(
      context,
      res.cloudOk
          ? 'Boleta anulada y sincronizada (SUNAT pendiente)'
          : 'Boleta anulada localmente (pendiente de sincronizar/SUNAT)',
      tipo: res.cloudOk ? TipoAvisoBoleta.exito : TipoAvisoBoleta.advertencia,
    );
  }
}
