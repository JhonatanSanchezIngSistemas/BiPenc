import 'dart:convert';
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/repositorios/remoto/ventas_correlativos_helper.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/servicios/servicio_supabase.dart';
import 'package:bipenc/servicios/servicio_yape.dart';
import 'package:bipenc/servicios/sunat/servicio_sunat.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Orquestador de cobro atómico (SQLite + Supabase Waterfall + SUNAT)
/// y consulta/mapeo de tickets recientes.
class CajaCobroOrchestrator {
  /// Crea el orquestador con proveedores opcionales para tests.
  CajaCobroOrchestrator({
    Future<int> Function(String serie)? obtenerUltimoRemoto,
    Future<String?> Function(String serie)? reservarCorrelativoOverride,
    Future<ResultadoEmisionSunat?> Function({
      required Venta venta,
      required String ventaIdSupabase,
      String? direccionCliente,
    })? emitirComprobanteRemoto,
  })  : _obtenerUltimoRemotoOverride = obtenerUltimoRemoto,
        _reservarCorrelativoOverride = reservarCorrelativoOverride,
        _emitirComprobanteOverride = emitirComprobanteRemoto;

  final Future<int> Function(String serie)? _obtenerUltimoRemotoOverride;
  final Future<String?> Function(String serie)? _reservarCorrelativoOverride;
  final Future<ResultadoEmisionSunat?> Function({
    required Venta venta,
    required String ventaIdSupabase,
    String? direccionCliente,
  })? _emitirComprobanteOverride;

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
    String? paymentEventId,
    bool? esAdminOverride,
  }) async {
    final bool esAdmin =
        esAdminOverride ?? (ServicioSesion().rol == RolesApp.admin);
    final bool requiereAprobacionAdmin =
        tipo != TipoComprobante.notaVenta && !esAdmin;
    final aliasVendedor = await ServicioBackend.obtenerAliasVendedorActual();
    final idempotencyKey = _generarUuidV4();
    final serieActiva = await _serieActivaParaTipo(tipo);
    final correlativoReservado = await _reservarCorrelativo(serieActiva);
    if (correlativoReservado != null &&
        correlativoReservado.trim().isNotEmpty) {
      final numeroReservado = VentasCorrelativosHelper.extraerNumeroCorrelativo(
        serieActiva,
        correlativoReservado,
      );
      if (numeroReservado > 0) {
        await RepositorioVentasLocal.sincronizarPisoCorrelativo(
          serieActiva,
          numeroReservado,
        );
      }
    } else {
      await _sincronizarPisoCorrelativoRemoto(tipo);
    }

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
      correlativo: correlativoReservado?.trim().isNotEmpty == true
          ? correlativoReservado!.trim()
          : null,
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
      estadoSunat: requiereAprobacionAdmin ? 'pendiente_aprobacion' : null,
    );

    final (syncSuccess, docId) =
        await ServicioBackend.insertarVentaWaterfall(ventaBase);
    await _conciliarPagoRecibido(
      paymentEventId: paymentEventId,
      ventaId: docId,
      metodoPago: metodoPago,
      syncSuccess: syncSuccess,
    );
    String? sunatHash;
    if (syncSuccess) {
      await ServicioDbLocal.marcarVentaSincronizada(localResult.ventaId);
      if (!requiereAprobacionAdmin) {
        sunatHash = await _intentarEmitirSunat(
          syncSuccess: syncSuccess,
          venta: ventaBase,
          ventaIdRemoto: docId,
          direccionCliente: direccionCliente,
        );
      }
    } else if (tipo != TipoComprobante.notaVenta) {
      RegistroApp.warn(
        'Emisión SUNAT omitida para $correlativo: falló el registro remoto '
        'en Supabase; la venta queda en cola pendiente.',
        tag: 'SUNAT_EMISION',
      );
    }

    return ventaBase.copyWith(
      id: correlativo,
      dbId: localResult.ventaId,
      synced: syncSuccess,
      orderListId: orderListId,
      hashCpb: sunatHash,
      estadoSunat: requiereAprobacionAdmin
          ? 'pendiente_aprobacion'
          : ventaBase.estadoSunat,
    );
  }

  Future<void> _conciliarPagoRecibido({
    required String? paymentEventId,
    required String? ventaId,
    required MetodoPago metodoPago,
    required bool syncSuccess,
  }) async {
    if (paymentEventId == null ||
        ventaId == null ||
        !syncSuccess ||
        metodoPago != MetodoPago.yapePlin) {
      return;
    }
    try {
      final conciliado = await ServicioYape.conciliarPaymentEvent(
        paymentEventId: paymentEventId,
        ventaId: ventaId,
      );
      if (!conciliado) {
        RegistroApp.warn(
          'El evento Yape/Plin seleccionado sigue pendiente para cierre de caja',
          tag: 'YAPE',
        );
      }
    } catch (e, st) {
      RegistroApp.warn(
        'Pago recibido no conciliado automáticamente; queda pendiente para cierre de caja',
        tag: 'YAPE',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<String?> _intentarEmitirSunat({
    required bool syncSuccess,
    required Venta venta,
    required String? ventaIdRemoto,
    String? direccionCliente,
  }) async {
    if (!syncSuccess || venta.tipoComprobante == TipoComprobante.notaVenta) {
      return null;
    }
    final idLimpio = (ventaIdRemoto ?? '').trim();
    if (idLimpio.isEmpty) {
      RegistroApp.warn(
        'Emisión SUNAT omitida para ${venta.correlativo}: sin ID remoto persistido.',
        tag: 'SUNAT_EMISION',
      );
      return null;
    }
    final override = _emitirComprobanteOverride;
    final emision = override != null
        ? await override(
            venta: venta,
            ventaIdSupabase: idLimpio,
            direccionCliente: direccionCliente,
          )
        : await ServicioSunat().emitirComprobanteRemoto(
            venta: venta,
            ventaIdSupabase: idLimpio,
            direccionCliente: direccionCliente,
          );
    return emision?.sunatHash;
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
      RegistroApp.error('Error obteniendo tickets recientes',
          tag: 'POS', error: e, stackTrace: st);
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
      id: correlativo?.isNotEmpty == true ? correlativo! : row['id'].toString(),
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

  Future<void> _sincronizarPisoCorrelativoRemoto(TipoComprobante tipo) async {
    try {
      final serie = await _serieActivaParaTipo(tipo);
      final maxRemoto = await _obtenerUltimoRemoto(serie);
      if (maxRemoto > 0) {
        await RepositorioVentasLocal.sincronizarPisoCorrelativo(
          serie,
          maxRemoto,
        );
      }
    } catch (e) {
      RegistroApp.warn(
        'Sync best-effort de correlativo omitido; se usará contador local',
        tag: 'CORRELATIVO',
        error: e,
      );
    }
  }

  Future<String> _serieActivaParaTipo(TipoComprobante tipo) async {
    final tipoDoc = switch (tipo) {
      TipoComprobante.factura => '01',
      TipoComprobante.notaVenta => '00',
      TipoComprobante.boleta => '03',
    };
    final cfg = await RepositorioConfigLocal.getCorrelativoConfig(
      tipoDoc: tipoDoc,
    );
    final serieCfg = cfg?['serie']?.toString().trim().toUpperCase();
    if (serieCfg != null && serieCfg.isNotEmpty) return serieCfg;
    return _resolverSerie(tipo, '');
  }

  Future<String?> _reservarCorrelativo(String serie) {
    final override = _reservarCorrelativoOverride;
    if (override != null) return override(serie);
    return VentasCorrelativosHelper(
      clientProvider: () => ServicioSupabase.client,
      maybeClientProvider: _maybeSupabaseClient,
    ).reservarCorrelativoPorSerie(serie);
  }

  Future<int> _obtenerUltimoRemoto(String serie) {
    final override = _obtenerUltimoRemotoOverride;
    if (override != null) return override(serie);
    return VentasCorrelativosHelper(
      clientProvider: () => ServicioSupabase.client,
      maybeClientProvider: _maybeSupabaseClient,
    ).obtenerUltimoNumeroSerieRemoto(
      serie,
      timeout: const Duration(seconds: 4),
    );
  }

  SupabaseClient? _maybeSupabaseClient() {
    try {
      return ServicioSupabase.client;
    } catch (e) {
      RegistroApp.debug(
        'Cliente Supabase no disponible: $e',
        tag: 'COBRO',
      );
      return null;
    }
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
