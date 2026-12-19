import 'dart:convert';
import '../../utilidades/registro_app.dart';
import 'producto.dart';
import 'metodo_pago.dart';

enum TipoComprobante { boleta, factura, notaVenta }

class Venta {
  final String id;
  final DateTime fecha;
  final TipoComprobante tipoComprobante;
  final String documentoCliente;
  final String? nombreCliente;
  final String? correlativo;
  final int? dbId;
  final String? hashCpb;
  final String? estadoSunat;

  // Matemática SUNAT
  final double operacionGravada; // Subtotal sin IGV
  final double igv; // 18%
  final double total;

  final List<ItemCarrito> items;

  // Seguimiento de despacho (Art 6.2)
  final bool despachado;
  final String serie;
  final MetodoPago metodoPago;
  final double montoRecibido;
  final bool synced;
  final double vuelto;
  final String? orderListId;
  final String? idempotencyKey;
  final String? aliasVendedor;

  Venta({
    required this.id,
    required this.fecha,
    required this.tipoComprobante,
    required this.documentoCliente,
    this.nombreCliente,
    this.correlativo,
    required this.operacionGravada,
    required this.igv,
    required this.total,
    this.serie = 'B001',
    required this.metodoPago,
    required this.montoRecibido,
    required this.vuelto,
    required this.items,
    this.dbId,
    this.despachado = false,
    this.synced = false,
    this.hashCpb,
    this.estadoSunat,
    this.orderListId,
    this.idempotencyKey,
    this.aliasVendedor,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fecha': fecha.toIso8601String(),
      'tipoComprobante': tipoComprobante.name,
      'documentoCliente': documentoCliente,
      'nombreCliente': nombreCliente,
      'correlativo': correlativo,
      'operacionGravada': operacionGravada,
      'igv': igv,
      'total': total,
      'serie': serie,
      'metodoPago': metodoPago.name,
      'montoRecibido': montoRecibido,
      'vuelto': vuelto,
      'items': items.map((x) => x.toJson()).toList(),
      'despachado': despachado ? 1 : 0,
      'synced': synced ? 1 : 0,
      'hashCpb': hashCpb,
      'order_list_id': orderListId,
      'idempotency_key': idempotencyKey,
      'alias_vendedor': aliasVendedor,
    };
  }

  /// Deserializador universal desde Map estándar (compatibilidad y UI)
  factory Venta.fromMap(Map<String, dynamic> map) {
    return Venta.fromDbLocal(map);
  }

  /// Deserializador canónico para filas de SQLite (`ventas_pendientes`)
  factory Venta.fromDbLocal(Map<String, dynamic> map) {
    // 1. Fecha de creación
    final rawFecha = map['creado_at'] ?? map['fecha'] ?? map['created_at'];
    DateTime parsedFecha = DateTime.now();
    if (rawFecha != null) {
      parsedFecha = DateTime.tryParse(rawFecha.toString()) ?? DateTime.now();
    }

    // 2. Tipo de Comprobante
    final parsedTipo = _parseTipoComprobante(map);
    final serieFinal = _resolveSerie(map, parsedTipo);

    // 3. Método de Pago
    final rawMetodo = map['metodo_pago'] ?? map['metodoPago'] ?? 'efectivo';
    MetodoPago parsedMetodo = MetodoPago.efectivo;
    final strMetodo = rawMetodo.toString().toUpperCase();
    if (strMetodo.contains('YAPE') || strMetodo.contains('PLIN')) {
      parsedMetodo = MetodoPago.yapePlin;
    } else if (strMetodo.contains('TARJETA')) {
      parsedMetodo = MetodoPago.tarjeta;
    }

    // 4. Reconstrucción de Ítems desde items_json si está disponible
    List<ItemCarrito> parsedItems = [];
    final rawItems = map['items'] ?? map['items_json'];
    if (rawItems is List) {
      parsedItems = rawItems
          .whereType<Map>()
          .map((i) => ItemCarrito.fromJson(Map<String, dynamic>.from(i)))
          .toList();
    } else if (rawItems is String && rawItems.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawItems);
        if (decoded is List) {
          parsedItems = decoded
              .whereType<Map>()
              .map((i) => ItemCarrito.fromJson(Map<String, dynamic>.from(i)))
              .toList();
        }
      } catch (e) {
        // Fallback seguro: lista vacía si el JSON de items está corrupto.
        RegistroApp.debug(
          'Error decodificando items de venta: $e',
          tag: 'VENTA',
        );
        parsedItems = [];
      }
    }

    return Venta(
      id: (map['correlativo'] ?? map['id'] ?? '').toString(),
      fecha: parsedFecha,
      tipoComprobante: parsedTipo,
      documentoCliente: (map['documento_cliente'] ?? map['documentoCliente'] ?? map['dni_cliente'] ?? '00000000').toString(),
      nombreCliente: map['nombre_cliente']?.toString() ?? map['nombreCliente']?.toString(),
      correlativo: map['correlativo']?.toString(),
      operacionGravada: ((map['subtotal'] ?? map['operacionGravada'] ?? map['operacion_gravada'] ?? 0.0) as num).toDouble(),
      igv: ((map['igv'] ?? 0.0) as num).toDouble(),
      total: ((map['total'] ?? 0.0) as num).toDouble(),
      serie: serieFinal,
      metodoPago: parsedMetodo,
      montoRecibido: ((map['monto_recibido'] ?? map['montoRecibido'] ?? map['total'] ?? 0.0) as num).toDouble(),
      vuelto: ((map['vuelto'] ?? 0.0) as num).toDouble(),
      items: parsedItems,
      dbId: (map['id'] is int) ? map['id'] as int : (map['dbId'] ?? map['id_local'] as int?),
      despachado: (map['despachado'] == 1 || map['despachado'] == true),
      synced: (map['sincronizado'] == 1 || map['synced'] == 1 || map['synced'] == true),
      hashCpb: map['hashCpb']?.toString() ?? map['hash_cpb']?.toString(),
      orderListId: map['order_list_id']?.toString(),
      idempotencyKey:
          (map['idempotency_key'] ?? map['idempotencyKey'])?.toString(),
      aliasVendedor:
          (map['alias_vendedor'] ?? map['aliasVendedor'])?.toString(),
    );
  }

  static TipoComprobante _parseTipoComprobante(Map<String, dynamic> map) {
    final rawTipo = map['tipo_comprobante'] ??
        map['tipoComprobante'] ??
        map['tipo_comprobante_cod'];
    if (rawTipo != null && rawTipo.toString().trim().isNotEmpty) {
      final strTipo = rawTipo.toString().trim().toLowerCase();
      if (strTipo == '01' || strTipo == 'factura') {
        return TipoComprobante.factura;
      }
      if (strTipo == 'nv' ||
          strTipo == '00' ||
          strTipo == 'notaventa' ||
          strTipo == 'nota_venta') {
        return TipoComprobante.notaVenta;
      }
      if (strTipo == '03' || strTipo == 'boleta') {
        return TipoComprobante.boleta;
      }
    }
    final corr = (map['correlativo'] ?? '').toString().toUpperCase();
    if (corr.startsWith('F')) return TipoComprobante.factura;
    if (corr.startsWith('NV')) return TipoComprobante.notaVenta;
    return TipoComprobante.boleta;
  }

  static String _resolveSerie(Map<String, dynamic> map, TipoComprobante tipo) {
    final explicit = map['serie']?.toString().trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final corr = (map['correlativo'] ?? '').toString().toUpperCase();
    if (tipo == TipoComprobante.factura || corr.startsWith('F')) return 'F001';
    if (tipo == TipoComprobante.notaVenta || corr.startsWith('NV')) {
      return 'NV01';
    }
    return 'B001';
  }

  Venta copyWith({
    String? id,
    DateTime? fecha,
    TipoComprobante? tipoComprobante,
    String? documentoCliente,
    String? nombreCliente,
    String? correlativo,
    double? operacionGravada,
    double? igv,
    double? total,
    List<ItemCarrito>? items,
    int? dbId,
    bool? despachado,
    String? serie,
    MetodoPago? metodoPago,
    double? montoRecibido,
    double? vuelto,
    bool? synced,
    String? hashCpb,
    String? estadoSunat,
    String? orderListId,
    String? idempotencyKey,
    String? aliasVendedor,
  }) {
    return Venta(
      id: id ?? this.id,
      fecha: fecha ?? this.fecha,
      tipoComprobante: tipoComprobante ?? this.tipoComprobante,
      documentoCliente: documentoCliente ?? this.documentoCliente,
      nombreCliente: nombreCliente ?? this.nombreCliente,
      correlativo: correlativo ?? this.correlativo,
      operacionGravada: operacionGravada ?? this.operacionGravada,
      igv: igv ?? this.igv,
      total: total ?? this.total,
      items: items ?? this.items,
      dbId: dbId ?? this.dbId,
      despachado: despachado ?? this.despachado,
      serie: serie ?? this.serie,
      metodoPago: metodoPago ?? this.metodoPago,
      montoRecibido: montoRecibido ?? this.montoRecibido,
      vuelto: vuelto ?? this.vuelto,
      synced: synced ?? this.synced,
      hashCpb: hashCpb ?? this.hashCpb,
      estadoSunat: estadoSunat ?? this.estadoSunat,
      orderListId: orderListId ?? this.orderListId,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      aliasVendedor: aliasVendedor ?? this.aliasVendedor,
    );
  }
}
