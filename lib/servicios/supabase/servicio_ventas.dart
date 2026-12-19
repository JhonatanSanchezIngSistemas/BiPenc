import 'package:supabase_flutter/supabase_flutter.dart';
import '../servicio_supabase.dart';
import '../../utilidades/registro_app.dart';

class ServicioVentasSupabase {
  static const String _colsPendientesSunat =
      'id, correlativo, tipo_comprobante_cod, sunat_tipo_cod, '
      'documento_cliente, nombre_cliente, total, subtotal, igv, metodo_pago, '
      'alias_vendedor, items, created_at, estado_sunat, anulado';

  static const String _colsItemsResumen =
      'venta_id, producto_nombre_snapshot, cantidad, precio_unitario, subtotal';

  static SupabaseClient _resolverClient([SupabaseClient? override]) =>
      override ?? ServicioSupabase.client;

  static SupabaseClient get _client => _resolverClient();

  /// Stream de ventas recientes en tiempo real.
  static Stream<List<Map<String, dynamic>>> streamVentas({int limit = 20}) {
    return _client
        .from('ventas')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .limit(limit);
  }

  /// Stream de pedidos (order_lists) en tiempo real.
  static Stream<List<Map<String, dynamic>>> streamPedidos({int limit = 50}) {
    return _client
        .from('order_lists')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .limit(limit);
  }

  /// Obtiene los ítems de una venta por su ID.
  static Future<List<Map<String, dynamic>>> fetchVentaItems(
    String ventaId, {
    int limit = 500,
  }) async {
    try {
      final res = await _client
          .from('venta_items')
          .select('id, venta_id, producto_id, descripcion, cantidad, precio_unitario, subtotal, descuento, sku')
          .eq('venta_id', ventaId)
          .limit(limit.clamp(1, 1000));
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      RegistroApp.error('Error obteniendo items de venta', tag: 'VENTAS', error: e);
      return [];
    }
  }

  /// Calcula métricas rápidas de ventas para hoy.
  static Future<Map<String, double>> fetchMetricasHoy({
    int limit = 1000,
  }) async {
    final now = DateTime.now();
    final inicioDia = DateTime(now.year, now.month, now.day).toIso8601String();
    try {
      final res = await _client
          .from('ventas')
          .select('total, metodo_pago, anulado')
          .gte('created_at', inicioDia)
          .limit(limit.clamp(1, 5000));
      return _agregarResumenVentas(res as List, incluirPlin: false);
    } catch (e) {
      RegistroApp.error('Error calculando métricas hoy', tag: 'VENTAS', error: e);
      return {'total': 0, 'efectivo': 0, 'yape': 0};
    }
  }

  /// Obtiene el resumen diario de ventas válidas (efectivo y Yape/Plin).
  static Future<Map<String, double>> resumenVentasHoy({
    SupabaseClient? client,
    int limit = 1000,
  }) async {
    final now = DateTime.now();
    final inicioDia = DateTime(now.year, now.month, now.day).toIso8601String();
    final res = await _resolverClient(client)
        .from('ventas')
        .select('total, metodo_pago, anulado, alias_vendedor, created_at')
        .gte('created_at', inicioDia)
        .limit(limit.clamp(1, 5000));
    return _agregarResumenVentas(res as List, incluirPlin: true);
  }

  /// Obtiene comprobantes pendientes de aprobación SUNAT ordenados por fecha.
  static Future<List<Map<String, dynamic>>> obtenerPendientesSunat({
    SupabaseClient? client,
    int limit = 50,
  }) async {
    final res = await _resolverClient(client)
        .from('ventas')
        .select(_colsPendientesSunat)
        .eq('estado_sunat', 'pendiente_aprobacion')
        .eq('anulado', false)
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 200));
    return (res as List).cast<Map<String, dynamic>>();
  }

  /// Cuenta los comprobantes pendientes de aprobación SUNAT hasta [limit].
  static Future<int> contarPendientesSunat({
    SupabaseClient? client,
    int limit = 50,
  }) async {
    final res = await _resolverClient(client)
        .from('ventas')
        .select('id')
        .eq('estado_sunat', 'pendiente_aprobacion')
        .eq('anulado', false)
        .limit(limit.clamp(1, 200));
    return (res as List).length;
  }

  /// Carga ítems resumidos de `venta_items` agrupados por `venta_id`.
  static Future<Map<String, List<Map<String, dynamic>>>> obtenerItemsPorVentaIds(
    List<String> ventaIds, {
    SupabaseClient? client,
    int limit = 300,
  }) async {
    if (ventaIds.isEmpty) return {};
    final res = await _resolverClient(client)
        .from('venta_items')
        .select(_colsItemsResumen)
        .inFilter('venta_id', ventaIds)
        .limit(limit.clamp(1, 1000));
    return _agruparItemsPorVenta(res as List);
  }

  /// Marca como anulada una venta pendiente antes de emitirla a SUNAT.
  static Future<void> rechazarVentaPendiente(
    Object ventaId, {
    SupabaseClient? client,
    String motivo = 'Rechazado por Admin antes de emitir a SUNAT',
  }) async {
    await _resolverClient(client).from('ventas').update({
      'anulado': true,
      'estado': 'ANULADO',
      'estado_sunat': 'ANULADO',
      'anulado_motivo': motivo,
    }).eq('id', ventaId);
  }

  static Map<String, double> _agregarResumenVentas(
    List rows, {
    required bool incluirPlin,
  }) {
    double total = 0, efe = 0, yap = 0;
    for (final r in rows) {
      if (r['anulado'] == true) continue;
      final t = (r['total'] as num?)?.toDouble() ?? 0;
      final m = (r['metodo_pago'] ?? '').toString().toLowerCase();
      total += t;
      if (m.contains('efect')) {
        efe += t;
      } else if (m.contains('yape') || (incluirPlin && m.contains('plin'))) {
        yap += t;
      }
    }
    return {'total': total, 'efectivo': efe, 'yape': yap};
  }

  static Map<String, List<Map<String, dynamic>>> _agruparItemsPorVenta(
    List rows,
  ) {
    final mapa = <String, List<Map<String, dynamic>>>{};
    for (final raw in rows) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final ventaId = item['venta_id']?.toString() ?? '';
      if (ventaId.isEmpty) continue;
      mapa.putIfAbsent(ventaId, () => []).add(item);
    }
    return mapa;
  }
}
