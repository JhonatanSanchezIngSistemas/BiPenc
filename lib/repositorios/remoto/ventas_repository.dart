import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/repositorios/remoto/ventas_correlativos_helper.dart';
import 'package:bipenc/repositorios/remoto/ventas_payload_mapper.dart';
import 'package:bipenc/repositorios/remoto/ventas_waterfall_legacy.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Contrato remoto para ventas, correlativos y conectividad en Supabase.
abstract interface class VentasRemotoRepository {
  Future<List<Map<String, dynamic>>> fetchVentaItemsSimple({
    String? ventaId,
    String? correlativo,
  });

  /// Obtiene el historial global de ventas en Supabase con sus ítems.
  Future<List<Map<String, dynamic>>> obtenerHistorialVentasRemoto({
    String? query,
    int limit = 120,
  });

  Future<Venta?> registrarVenta({
    required List<ItemCarrito> items,
    required double total,
    required String alias,
    required String metodoPago,
    required String tipoDocumento,
    String? dniRuc,
    String? nombreCliente,
  });

  Future<bool> anularVentaEnNube({
    required String correlativo,
    required String motivo,
    required String aliasUsuario,
  });

  Future<(bool success, String? docId)> insertarVentaWaterfall(Venta venta);
  Future<String> generarSiguienteCorrelativo(String alias);
  String generarCorrelativoFallback({String? alias, String? motivo});
  Future<List<Map<String, dynamic>>> obtenerConfigCorrelativos();
  Future<void> upsertConfigCorrelativo({
    required String tipoDocumento,
    required String serie,
    required int ultimoNumero,
  });
  Future<bool> resetVentasProduccion();
  Future<bool> tieneConexionRemota();
}

/// Implementación Supabase de [VentasRemotoRepository].
class SupabaseVentasRepository implements VentasRemotoRepository {
  SupabaseVentasRepository({
    SupabaseClient? client,
    SupabaseClient Function()? clientProvider,
    SupabaseClient? Function()? maybeClientProvider,
  })  : _clientProvider =
            clientProvider ??
            (client != null ? () => client : () => Supabase.instance.client),
        _maybeClientProvider =
            maybeClientProvider ??
            (client != null
                ? () => client
                : () {
                    try {
                      return Supabase.instance.client;
                    } catch (e) {
                      RegistroApp.debug(
                        'Cliente Supabase no disponible: $e',
                        tag: 'VENTAS',
                      );
                      return null;
                    }
                  });

  final SupabaseClient Function() _clientProvider;
  final SupabaseClient? Function() _maybeClientProvider;
  late final VentasWaterfallLegacy _legacy =
      VentasWaterfallLegacy(_clientProvider);
  late final VentasCorrelativosHelper _correlativos = VentasCorrelativosHelper(
    clientProvider: _clientProvider,
    maybeClientProvider: _maybeClientProvider,
  );

  SupabaseClient get _client => _clientProvider();

  static const String _historialVentasSelect =
      'id, correlativo, serie, fecha, created_at, total, subtotal, '
      'operacion_gravada, igv, metodo_pago, documento_cliente, '
      'nombre_cliente, alias_vendedor, tipo_comprobante_cod, '
      'estado_sunat, sunat_hash, sunat_qr_string, anulado, despachado, '
      'venta_items(producto_id, producto_nombre_snapshot, cantidad, '
      'precio_unitario, subtotal, presentacion_id)';

  @override
  Future<List<Map<String, dynamic>>> obtenerHistorialVentasRemoto({
    String? query,
    int limit = 120,
  }) async {
    final client = _maybeClientProvider();
    if (client == null) return const [];
    try {
      var req = client.from('ventas').select(_historialVentasSelect);
      final q = _sanitizarFiltroHistorial(query);
      if (q.isNotEmpty) {
        req = req.or(
          'correlativo.ilike.%$q%,nombre_cliente.ilike.%$q%,documento_cliente.ilike.%$q%',
        );
      }
      final rows = await req
          .order('created_at', ascending: false)
          .limit(limit.clamp(1, 500))
          .timeout(const Duration(seconds: 8));
      return List<Map<String, dynamic>>.from(
        (rows as List).map((e) => Map<String, dynamic>.from(e as Map)),
      );
    } catch (e) {
      RegistroApp.warn(
        'No se pudo obtener historial global de ventas remoto: $e',
        tag: 'VENTAS',
      );
      return const [];
    }
  }

  String _sanitizarFiltroHistorial(String? query) => (query ?? '')
      .trim()
      .replaceAll(',', ' ')
      .replaceAll('(', '')
      .replaceAll(')', '');

  @override
  Future<List<Map<String, dynamic>>> fetchVentaItemsSimple({
    String? ventaId,
    String? correlativo,
  }) async {
    try {
      if (ventaId == null && correlativo == null) return [];
      String? resolvedVentaId = ventaId;
      if (resolvedVentaId == null && correlativo != null) {
        try {
          final venta = await _client
              .from('ventas')
              .select('id')
              .eq('correlativo', correlativo)
              .maybeSingle();
          resolvedVentaId = venta?['id']?.toString();
        } catch (e) {
          RegistroApp.warn('No se pudo resolver venta_id por correlativo', tag: 'VENTA_ITEMS', error: e);
          return [];
        }
      }
      if (resolvedVentaId == null) return [];
      final data = await _client
          .from('venta_items')
          .select('id, venta_id, producto_id, descripcion, cantidad, precio_unitario, subtotal, descuento, sku')
          .eq('venta_id', resolvedVentaId)
          .limit(500)
          .timeout(const Duration(seconds: 15));
      return (data as List).map((e) => e as Map<String, dynamic>).toList();
    } catch (e) {
      RegistroApp.error('Error fetchVentaItemsSimple', tag: 'VENTA_ITEMS', error: e);
      return [];
    }
  }

  @override
  Future<Venta?> registrarVenta({
    required List<ItemCarrito> items,
    required double total,
    required String alias,
    required String metodoPago,
    required String tipoDocumento,
    String? dniRuc,
    String? nombreCliente,
  }) async {
    try {
      final itemsData = VentasWaterfallLegacy.buildLegacyItemsJson(items);

      final ivaRate = await ServicioConfiguracion.obtenerIGVActual();
      final desglose = CalculadorFiscal.desglosar(total, tasa: ivaRate);
      final response = await _client
          .from('ventas')
          .insert({
            'correlativo': null,
            'serie': 'B001',
            'tipo_comprobante_cod': tipoDocumento == 'BOLETA' ? '03' : '01',
            'items': itemsData,
            'total': total,
            'subtotal': desglose.operacionGravada,
            'operacion_gravada': desglose.operacionGravada,
            'igv': desglose.igv,
            'alias_vendedor': alias,
            'metodo_pago': metodoPago,
            'tipo_documento': tipoDocumento,
            'dni_ruc': dniRuc,
            'nombre_cliente': nombreCliente,
            'estado_sunat': 'EMITIDO',
          })
          .select('id, created_at, correlativo, operacion_gravada, igv, total, serie')
          .single();

      RegistroApp.info('Venta registrada: ${response['correlativo']} total=S/$total', tag: 'VENTAS');
      VentasPayloadMapper.registrarAuditoriaItemsSinStock(
        ventaId: response['id']?.toString(),
        correlativo: response['correlativo']?.toString(),
        items: items,
      );

      return Venta.fromMap({
        'id': response['id'].toString(),
        'fecha': response['created_at'] ?? DateTime.now().toIso8601String(),
        'tipoComprobante': tipoDocumento == 'BOLETA' ? 'boleta' : 'factura',
        'documentoCliente': dniRuc ?? '00000000',
        'nombreCliente': nombreCliente,
        'correlativo': response['correlativo'],
        'operacionGravada': (response['operacion_gravada'] ?? 0.0).toDouble(),
        'igv': (response['igv'] ?? 0.0).toDouble(),
        'total': (response['total'] ?? 0.0).toDouble(),
        'serie': response['serie'] ?? 'B001',
        'metodoPago': metodoPago.toLowerCase(),
        'montoRecibido': total,
        'vuelto': 0.0,
        'items': itemsData,
        'despachado': 0,
      });
    } catch (e) {
      RegistroApp.error('Error registrando venta', tag: 'VENTAS', error: e);
      return null;
    }
  }

  @override
  Future<bool> anularVentaEnNube({
    required String correlativo,
    required String motivo,
    required String aliasUsuario,
  }) async {
    try {
      final res = await _client
          .rpc('anular_venta_con_reversion', params: {
            'p_correlativo': correlativo.trim(),
            'p_motivo': motivo.trim(),
            'p_alias_usuario': aliasUsuario.trim(),
            'p_motivo_cod': '01',
          })
          .timeout(const Duration(seconds: 20));
      return res is Map && res['ok'] == true;
    } catch (e) {
      RegistroApp.error('Error anulando venta con reversión en nube', tag: 'VENTAS', error: e);
      return false;
    }
  }

  @override
  Future<(bool success, String? docId)> insertarVentaWaterfall(Venta venta) async {
    try {
      if (!await tieneConexionRemota()) {
        RegistroApp.warning('Sin conexión. Venta será guardada offline.', tag: 'WATERFALL');
        return (false, null);
      }
      final res = await _client
          .rpc('registrar_venta_v2', params: {
            'p_idempotency_key': VentasPayloadMapper.resolverIdempotencyKey(venta),
            'p_venta': VentasPayloadMapper.buildVentaPayloadV2(venta),
            'p_items': VentasPayloadMapper.buildItemsPayloadV2(venta),
            'p_pagos': VentasPayloadMapper.buildPagosPayloadV2(venta),
            'p_permitir_sin_stock': true,
          })
          .timeout(const Duration(seconds: 30));
      final docId = VentasPayloadMapper.extractVentaIdFromV2Response(res);
      VentasPayloadMapper.registrarAuditoriaItemsSinStock(
        ventaId: docId,
        correlativo: venta.correlativo ?? venta.id,
        items: venta.items,
      );
      RegistroApp.info(
        'Venta guardada en Supabase: $docId | Total: S/.${venta.total.toStringAsFixed(2)}',
        tag: 'WATERFALL',
      );
      return (true, docId);
    } on PostgrestException catch (e) {
      if (VentasPayloadMapper.isMissingRpcError(e)) {
        return _legacy.fallbackLegacyWaterfall(venta);
      }
      RegistroApp.error('Error PostgreSQL al guardar venta: ${e.message}', tag: 'WATERFALL', error: e);
      return (false, e.message);
    } on TimeoutException {
      RegistroApp.warning('Timeout guardando en Supabase. Fallback a SQLite.', tag: 'WATERFALL');
      return (false, null);
    } on SocketException {
      RegistroApp.warning('Red no disponible guardando en Supabase. Fallback a SQLite.', tag: 'WATERFALL');
      return (false, null);
    } catch (e, st) {
      RegistroApp.error('Error inesperado en Waterfall sync', tag: 'WATERFALL', error: e, stackTrace: st);
      return (false, null);
    }
  }

  @override
  Future<String> generarSiguienteCorrelativo(String alias) =>
      _correlativos.generarSiguienteCorrelativo(alias);

  @override
  String generarCorrelativoFallback({String? alias, String? motivo}) =>
      _correlativos.generarCorrelativoFallback(alias: alias, motivo: motivo);

  @override
  Future<List<Map<String, dynamic>>> obtenerConfigCorrelativos() =>
      _correlativos.obtenerConfigCorrelativos();

  @override
  Future<void> upsertConfigCorrelativo({
    required String tipoDocumento,
    required String serie,
    required int ultimoNumero,
  }) =>
      _correlativos.upsertConfigCorrelativo(
        tipoDocumento: tipoDocumento,
        serie: serie,
        ultimoNumero: ultimoNumero,
      );

  @override
  Future<bool> resetVentasProduccion() => _correlativos.resetVentasProduccion();

  @override
  Future<bool> tieneConexionRemota() async {
    try {
      await _client
          .from('perfiles')
          .select('id')
          .limit(1)
          .maybeSingle()
          .timeout(const Duration(seconds: 4));
      return true;
    } on PostgrestException {
      return true;
    } on TimeoutException {
      return false;
    } on SocketException {
      return false;
    } catch (e, st) {
      RegistroApp.warn(
        'Fallo verificando conectividad Supabase',
        tag: 'VENTAS',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }
}
