import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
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

  SupabaseClient get _client => _clientOverride ?? Supabase.instance.client;

  /// Obtiene la cantidad de comprobantes pendientes de aprobación SUNAT.
  Future<int?> cargarConteoPendientesSunat() async {
    try {
      final res = await _client
          .from('ventas')
          .select('id')
          .eq('estado_sunat', 'pendiente_aprobacion')
          .eq('anulado', false)
          .limit(50);
      return (res as List).length;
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
    final now = DateTime.now();
    final inicioDia = DateTime(now.year, now.month, now.day).toIso8601String();
    try {
      final res = await _client
          .from('ventas')
          .select('total, metodo_pago, anulado, alias_vendedor, created_at')
          .gte('created_at', inicioDia);
      return _agregarVentas(res as List);
    } catch (e) {
      RegistroApp.warn('Error cargando metricas nube',
          tag: 'ADMIN', error: e);
      return null;
    }
  }

  /// Obtiene los registros recientes de auditoría local.
  Future<List<Map<String, dynamic>>> cargarAuditoriaLocal({int limit = 50}) {
    return ServicioDbLocal.obtenerAuditLogs(limit: limit);
  }

  ResumenVentasHoy _agregarVentas(List ventas) {
    double total = 0;
    double efectivo = 0;
    double yape = 0;
    for (final r in ventas) {
      if (r['anulado'] == true) continue;
      final monto = (r['total'] as num?)?.toDouble() ?? 0;
      final metodo = (r['metodo_pago'] ?? '').toString().toLowerCase();
      total += monto;
      if (metodo.contains('efect')) {
        efectivo += monto;
      } else if (metodo.contains('yape') || metodo.contains('plin')) {
        yape += monto;
      }
    }
    return ResumenVentasHoy(total: total, efectivo: efectivo, yape: yape);
  }
}
