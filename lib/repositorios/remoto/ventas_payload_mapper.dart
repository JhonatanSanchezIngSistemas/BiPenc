import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Utilidades puras de mapeo de payloads, compatibilidad de columnas
/// y auditoría `[VENTA_SIN_STOCK]` para ventas remotas en Supabase.
abstract final class VentasPayloadMapper {
  static final _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static bool isMissingColumnError(PostgrestException e, String columnName) =>
      e.code == 'PGRST204' &&
      e.message.toLowerCase().contains(columnName.toLowerCase());

  static bool isMissingRpcError(PostgrestException e) =>
      e.code == 'PGRST202' ||
      e.code == '42883' ||
      (e.message.contains('registrar_venta_v2') &&
          e.message.contains('Could not find the function'));

  static Map<String, dynamic>? nextVentaPayloadForCompatibility(
    Map<String, dynamic> currentPayload,
    PostgrestException e,
  ) {
    if (isMissingColumnError(e, 'despachado') &&
        currentPayload.containsKey('despachado')) {
      return _dropKey(currentPayload, 'despachado', 'sin ese campo');
    }
    if (isMissingColumnError(e, 'dni_cliente') &&
        currentPayload.containsKey('dni_cliente')) {
      final next = Map<String, dynamic>.from(currentPayload);
      final dni = next.remove('dni_cliente');
      if (!next.containsKey('dni_ruc') && dni != null) {
        next['dni_ruc'] = dni;
        RegistroApp.warning('Compat: "dni_cliente" ausente; reintentando con "dni_ruc"', tag: 'WATERFALL');
      } else if (!next.containsKey('documento_cliente') && dni != null) {
        next['documento_cliente'] = dni;
        RegistroApp.warning('Compat: "dni_cliente" ausente; reintentando con "documento_cliente"', tag: 'WATERFALL');
      } else {
        RegistroApp.warning('Compat: "dni_cliente" ausente; reintentando sin documento', tag: 'WATERFALL');
      }
      return next;
    }
    if (isMissingColumnError(e, 'dni_ruc') &&
        currentPayload.containsKey('dni_ruc')) {
      final next = Map<String, dynamic>.from(currentPayload);
      final dni = next.remove('dni_ruc');
      if (!next.containsKey('documento_cliente') && dni != null) {
        next['documento_cliente'] = dni;
      }
      RegistroApp.warning('Compat: "dni_ruc" ausente; reintentando con "documento_cliente"', tag: 'WATERFALL');
      return next;
    }
    if (isMissingColumnError(e, 'documento_cliente') &&
        currentPayload.containsKey('documento_cliente')) {
      return _dropKey(currentPayload, 'documento_cliente', 'sin documento de cliente');
    }
    if (isMissingColumnError(e, 'order_list_id') &&
        currentPayload.containsKey('order_list_id')) {
      return _dropKey(currentPayload, 'order_list_id', 'sin link a pedido');
    }
    return null;
  }

  static Map<String, dynamic> _dropKey(
    Map<String, dynamic> payload,
    String key,
    String detail,
  ) {
    RegistroApp.warning('Compat: columna "$key" no existe; reintentando $detail', tag: 'WATERFALL');
    return Map<String, dynamic>.from(payload)..remove(key);
  }

  static bool isValidUuid(String? value) =>
      value != null && _uuidRegex.hasMatch(value.trim());

  static String resolverIdempotencyKey(Venta venta) {
    final existing = venta.idempotencyKey?.trim();
    if (isValidUuid(existing)) return existing!;
    final seed = (venta.correlativo ?? venta.id).trim();
    final bytes = List<int>.from(md5.convert(utf8.encode(seed)).bytes);
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  static String mapSunatTipoCod(TipoComprobante tipo) => switch (tipo) {
        TipoComprobante.factura => '01',
        TipoComprobante.notaVenta => 'NV',
        TipoComprobante.boleta => '03',
      };

  static String mapMetodoPagoSql(MetodoPago metodo) => switch (metodo) {
        MetodoPago.yapePlin => 'yape',
        MetodoPago.tarjeta => 'tarjeta',
        MetodoPago.efectivo => 'efectivo',
      };

  static Map<String, dynamic> buildVentaPayloadV2(Venta venta) {
    final sunatCod = mapSunatTipoCod(venta.tipoComprobante);
    final orderUuid = isValidUuid(venta.orderListId) ? venta.orderListId : null;
    final docIdUuid = isValidUuid(venta.id) ? venta.id : null;
    final fechaUtcIso = venta.fecha.toUtc().toIso8601String();
    return {
      if (docIdUuid != null) 'id': docIdUuid,
      'correlativo': venta.correlativo ?? venta.id,
      'serie': venta.serie,
      'fecha': fechaUtcIso,
      'total': venta.total,
      'subtotal': venta.operacionGravada,
      'operacion_gravada': venta.operacionGravada,
      'igv': venta.igv,
      'metodo_pago': mapMetodoPagoSql(venta.metodoPago),
      'documento_cliente': venta.documentoCliente,
      'nombre_cliente': venta.nombreCliente,
      if (venta.aliasVendedor != null) 'alias_vendedor': venta.aliasVendedor,
      'tipo_comprobante_cod': sunatCod,
      'sunat_tipo_cod': sunatCod,
      'estado_sunat': sunatCod == 'NV'
          ? 'no_aplica'
          : (venta.estadoSunat ?? 'pendiente'),
      'despachado': venta.despachado,
      if (orderUuid != null) 'order_list_id': orderUuid,
      'client_created_at': fechaUtcIso,
    };
  }

  static List<Map<String, dynamic>> buildItemsPayloadV2(Venta venta) =>
      venta.items.map((i) {
        final baseSinIgv = i.afectacionIgv == '10' ? i.subtotal / 1.18 : i.subtotal;
        return {
          'producto_id': int.tryParse(i.producto.id.trim()),
          'presentacion_id': i.presentacion.id,
          'cantidad': i.cantidad,
          'factor_conversion': i.presentacion.conversionFactor,
          'precio_unitario': i.precioActual,
          'precio_lista': i.presentacion.getPriceByType('NORMAL'),
          'precio_override': i.manualPriceOverride,
          'subtotal': i.subtotal,
          'afectacion_igv': i.afectacionIgv,
          'igv_item': double.parse((i.subtotal - baseSinIgv).toStringAsFixed(2)),
          'producto_nombre_snapshot': i.producto.nombre,
        };
      }).toList(growable: false);

  static List<Map<String, dynamic>> buildPagosPayloadV2(Venta venta) =>
      venta.total <= 0
          ? const []
          : [{'metodo': mapMetodoPagoSql(venta.metodoPago), 'monto': venta.total}];

  static List<Map<String, dynamic>> itemsForVentaItemsFromVenta(Venta venta) =>
      venta.items
          .map((i) => {
                'producto_id': i.producto.id,
                'presentacion_id': i.presentacion.id,
                'cantidad': i.cantidad,
                'precio_unitario': i.precioActual,
                'subtotal': i.subtotal,
                'precio_override': i.manualPriceOverride,
              })
          .toList(growable: false);

  static String? extractVentaIdFromV2Response(dynamic res) {
    if (res is Map && res['venta_id'] != null) return res['venta_id'].toString();
    if (res is String && res.isNotEmpty) return res;
    return res?.toString();
  }

  /// Registra trazas de auditoría `[VENTA_SIN_STOCK]` para ítems sin stock suficiente.
  static void registrarAuditoriaItemsSinStock({
    required String? ventaId,
    required String? correlativo,
    required List<ItemCarrito> items,
  }) {
    final refVenta =
        (ventaId != null && ventaId.isNotEmpty) ? ventaId : (correlativo ?? 'SIN_ID');
    final refCorr =
        (correlativo != null && correlativo.isNotEmpty) ? correlativo : refVenta;
    for (final item in items) {
      final stockActual = item.producto.stockActual;
      final unidadesRequeridas = item.unidadesTotales;
      if (stockActual <= 0 || stockActual < unidadesRequeridas) {
        RegistroApp.warn(
          'venta_id=$refVenta correlativo=$refCorr '
          'producto_id=${item.producto.id} nombre="${item.producto.nombre}" '
          'cantidad=${item.cantidad} unidades=$unidadesRequeridas '
          'stock_actual=$stockActual',
          tag: 'VENTA_SIN_STOCK',
        );
      }
    }
  }
}
