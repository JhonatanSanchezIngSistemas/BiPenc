import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/sunat/servicio_sunat.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Orquestador de cobro atómico (SQLite + Supabase Waterfall + SUNAT)
/// y consulta/mapeo de tickets recientes.
class CajaCobroOrchestrator {
  /// Registra la venta localmente de forma atómica e intenta sincronizarla.
  Future<Venta> procesarVenta({
    required List<ItemCarrito> items,
    required double totalCobrar,
    required double operacionGravada,
    required double igv,
    required MetodoPago metodoPago,
    required double montoRecibido,
    required double vuelto,
    required TipoComprobante tipo,
    String? docCliente,
    String? nombreCliente,
    String? direccionCliente,
    String? orderListId,
  }) async {
    final aliasVendedor = await ServicioBackend.obtenerAliasVendedorActual();
    final idempotencyKey = _generarUuidV4();

    final ({int ventaId, String correlativo}) localResult =
        await ServicioDbLocal.guardarVentaPendienteAtomica(
      items: items,
      total: totalCobrar,
      subtotal: operacionGravada,
      igv: igv,
      aliasVendedor: aliasVendedor,
      documentoCliente: docCliente,
      nombreCliente: nombreCliente,
      tipoComprobante: tipo,
      metodoPago: metodoPago.name,
      estaSincronizado: false,
      orderListId: orderListId,
      idempotencyKey: idempotencyKey,
    );

    final correlativo = localResult.correlativo;
    final ventaBase = Venta(
      id: correlativo,
      correlativo: correlativo,
      serie: _resolverSerie(tipo, correlativo),
      fecha: DateTime.now(),
      tipoComprobante: tipo,
      documentoCliente: docCliente ?? '00000000',
      nombreCliente: nombreCliente,
      operacionGravada: operacionGravada,
      igv: igv,
      total: totalCobrar,
      metodoPago: metodoPago,
      montoRecibido: montoRecibido,
      vuelto: vuelto,
      items: List.from(items),
      orderListId: orderListId,
      idempotencyKey: idempotencyKey,
      aliasVendedor: aliasVendedor,
    );

    final (syncSuccess, docId) =
        await ServicioBackend.insertarVentaWaterfall(ventaBase);
    String? sunatHash;
    if (syncSuccess) {
      await ServicioDbLocal.marcarVentaSincronizada(localResult.ventaId);
      if (tipo != TipoComprobante.notaVenta) {
        final emision = await ServicioSunat().emitirComprobanteRemoto(
          venta: ventaBase,
          ventaIdSupabase: docId,
          direccionCliente: direccionCliente,
        );
        sunatHash = emision?.sunatHash;
      }
    }

    return ventaBase.copyWith(
      id: correlativo,
      dbId: localResult.ventaId,
      synced: syncSuccess,
      orderListId: orderListId,
      hashCpb: sunatHash,
    );
  }

  /// Obtiene los últimos tickets almacenados en SQLite local.
  Future<List<Venta>> obtenerUltimosTickets({int limit = 30}) async {
    try {
      final rows = await ServicioDbLocal.getUltimasVentas(
        limit: limit,
        includeAnuladas: true,
      );
      final iva = await ServicioConfiguracion.obtenerIGVActual();
      return mapRowsToVentas(rows, ivaRate: iva);
    } catch (e, st) {
      debugPrint('Error obteniendo tickets recientes: $e\n$st');
      return [];
    }
  }

  /// Helper puro para transformar filas SQLite a modelo [Venta].
  static List<Venta> mapRowsToVentas(
    List<Map<String, dynamic>> rows, {
    double ivaRate = 0.18,
  }) {
    final tickets = <Venta>[];
    for (final row in rows) {
      try {
        tickets.add(_mapSingleRow(row, ivaRate));
      } catch (e, st) {
        RegistroApp.warn(
          'Fila de ticket malformada en almacenamiento local',
          tag: 'TICKETS',
          error: e,
          stackTrace: st,
        );
      }
    }
    return tickets;
  }

  static Venta _mapSingleRow(Map<String, dynamic> row, double ivaRate) {
    final items = _decodeItems(row['items_json']);
    final total = ((row['total'] ?? 0) as num).toDouble();
    final desglose = CalculadorFiscal.desglosar(total, tasa: ivaRate);
    final subtotal = row['subtotal'] != null
        ? double.tryParse(row['subtotal'].toString()) ??
            desglose.operacionGravada
        : desglose.operacionGravada;
    final igvValue = row['igv'] != null
        ? double.tryParse(row['igv'].toString()) ?? desglose.igv
        : desglose.igv;
    final correlativo = row['correlativo']?.toString();
    final fecha = DateTime.tryParse((row['creado_at'] ?? '').toString()) ??
        DateTime.now();

    return Venta(
      id: correlativo?.isNotEmpty == true
          ? correlativo!
          : row['id'].toString(),
      correlativo: correlativo,
      fecha: fecha,
      tipoComprobante: (correlativo?.contains('F') ?? false)
          ? TipoComprobante.factura
          : TipoComprobante.boleta,
      documentoCliente: (row['documento_cliente'] ?? '').toString().isNotEmpty
          ? row['documento_cliente'].toString()
          : '00000000',
      nombreCliente: row['nombre_cliente']?.toString(),
      operacionGravada: subtotal,
      igv: igvValue,
      total: total,
      metodoPago: MetodoPago.values.firstWhere(
        (e) =>
            e.name.toUpperCase() ==
            (row['metodo_pago']?.toString().toUpperCase() ?? 'EFECTIVO'),
        orElse: () => MetodoPago.efectivo,
      ),
      montoRecibido: total,
      vuelto: 0,
      items: items,
      dbId: row['id'] as int?,
      despachado: (row['despachado'] ?? 0) == 1,
      synced: (row['sincronizado'] ?? 0) == 1,
    );
  }

  static List<ItemCarrito> _decodeItems(dynamic rawJson) {
    final decoded = jsonDecode((rawJson ?? '[]').toString());
    final items = <ItemCarrito>[];
    if (decoded is! List) return items;
    for (final raw in decoded) {
      try {
        if (raw is Map<String, dynamic>) {
          items.add(ItemCarrito.fromJson(raw));
        } else if (raw is Map) {
          items.add(ItemCarrito.fromJson(Map<String, dynamic>.from(raw)));
        }
      } catch (e) {
        RegistroApp.warn('Item de carrito corrupto en ticket',
            tag: 'TICKETS', error: e);
      }
    }
    return items;
  }

  String _generarUuidV4() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  String _resolverSerie(TipoComprobante tipo, String correlativo) {
    final upper = correlativo.toUpperCase();
    if (upper.startsWith('F') || tipo == TipoComprobante.factura) {
      return 'F001';
    }
    if (upper.startsWith('NV') || tipo == TipoComprobante.notaVenta) {
      return 'NV01';
    }
    return 'B001';
  }
}
