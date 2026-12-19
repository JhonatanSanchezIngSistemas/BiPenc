import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/supabase/servicio_ventas.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Resumen agregado de ventas diarias provenientes de la nube.
class ResumenVentasHoy {
  /// Crea un resumen de ventas globales del día.
  const ResumenVentasHoy({
    required this.total,
    required this.efectivo,
    required this.yape,
  });

  /// Total vendido en todas las cajas (excluyendo anulaciones).
  final double total;

  /// Total cobrado en efectivo.
  final double efectivo;

  /// Total cobrado mediante Yape o Plin.
  final double yape;
}

/// Repositorio ligero de consultas para el tablero de administración.
class ServicioDatosTableroAdmin {
  /// Crea el servicio usando el cliente de Supabase provisto o el global.
  ServicioDatosTableroAdmin({SupabaseClient? client})
      : _clientOverride = client;

  final SupabaseClient? _clientOverride;

  /// Obtiene la cantidad de comprobantes pendientes de aprobación SUNAT.
  Future<int?> cargarConteoPendientesSunat() async {
    try {
      return await ServicioVentasSupabase.contarPendientesSunat(
        client: _clientOverride,
        limit: 50,
      );
    } catch (e) {
      RegistroApp.warn('Error cargando conteo pendientes SUNAT',
          tag: 'ADMIN', error: e);
      return null;
    }
  }

  /// Obtiene el estado de la configuración de carritos en vivo.
  Future<bool?> cargarLiveCartsEnabled() async {
    try {
      return await ServicioConfiguracion.getLiveCartsEnabled();
    } catch (e, st) {
      RegistroApp.warn(
        'Error cargando configuración de live carts en tablero admin',
        tag: 'ADMIN',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// Consulta y agrega las ventas válidas registradas desde el inicio del día.
  Future<ResumenVentasHoy?> cargarResumenVentasHoy() async {
    try {
      final resumen = await ServicioVentasSupabase.resumenVentasHoy(
        client: _clientOverride,
      );
      return ResumenVentasHoy(
        total: resumen['total'] ?? 0,
        efectivo: resumen['efectivo'] ?? 0,
        yape: resumen['yape'] ?? 0,
      );
    } catch (e) {
      RegistroApp.warn('Error cargando metricas nube',
          tag: 'ADMIN', error: e);
      return null;
    }
  }

  static const _accionesRuido = {
    'REIMPRESION',
    'ELIMINAR_ITEM',
    'CONSULTA_DNI',
    'CONSULTA_RUC',
    'IMPRESION',
  };

  /// Obtiene los registros más importantes de auditoría local.
  Future<List<Map<String, dynamic>>> cargarAuditoriaLocal({
    int limit = 50,
  }) async {
    final rows = await ServicioDbLocal.obtenerAuditLogs(limit: limit * 3);
    final filtrados = rows.where((row) {
      final accion = (row['accion'] ?? '').toString().trim().toUpperCase();
      return accion.isNotEmpty && !_accionesRuido.contains(accion);
    });
    return filtrados.take(limit).toList();
  }
}
