import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/repositorios/remoto/ventas_payload_mapper.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Fallback legacy de inserción Waterfall cuando `registrar_venta_v2` no existe.
class VentasWaterfallLegacy {
  VentasWaterfallLegacy(this._clientProvider);

  final SupabaseClient Function() _clientProvider;

  SupabaseClient get _client => _clientProvider();

  /// Convierte ítems de carrito al formato JSON legacy usado en `ventas.items`.
  static List<Map<String, dynamic>> buildLegacyItemsJson(
    List<ItemCarrito> items, {
    bool useSkuCode = true,
  }) =>
      items
          .map((i) => {
                'sku': useSkuCode && i.producto.skuCode.isNotEmpty
                    ? i.producto.skuCode
                    : i.producto.id,
                'nombre': i.producto.nombre,
                'marca': i.producto.marca,
                'cantidad': i.cantidad,
                'presentacion_id': i.presentacion.id,
                'presentacion_nombre': i.presentacion.name,
                'unidades_totales': i.unidadesTotales,
                'precio': i.precioActual,
              })
          .toList();

  /// Inserta una venta usando el flujo legacy (RPC v1 o insert + `venta_items`).
  Future<(bool success, String? docId)> fallbackLegacyWaterfall(
    Venta venta,
  ) async {
    final itemsData = buildLegacyItemsJson(venta.items, useSkuCode: false);
    final docData = {
      'correlativo': venta.correlativo ?? venta.id,
      'serie': venta.serie,
      'tipo_comprobante_cod':
          VentasPayloadMapper.mapSunatTipoCod(venta.tipoComprobante),
      'items': itemsData,
      'nombre_cliente': venta.nombreCliente,
      'dni_cliente': venta.documentoCliente,
      if (VentasPayloadMapper.isValidUuid(venta.orderListId))
        'order_list_id': venta.orderListId,
      'operacion_gravada': venta.operacionGravada,
      'subtotal': venta.operacionGravada,
      'igv': venta.igv,
      'total': venta.total,
      'metodo_pago': venta.metodoPago.name.toUpperCase(),
      'despachado': venta.despachado,
    };
    final docId = await _insertVentaWithItemsBestEffort(
      ventaPayload: docData,
      itemsNormalized: VentasPayloadMapper.itemsForVentaItemsFromVenta(venta),
    );
    VentasPayloadMapper.registrarAuditoriaItemsSinStock(
      ventaId: docId,
      correlativo: venta.correlativo ?? venta.id,
      items: venta.items,
    );
    return (true, docId);
  }

  Future<String> _insertVentaWithItemsBestEffort({
    required Map<String, dynamic> ventaPayload,
    required List<Map<String, dynamic>> itemsNormalized,
  }) async {
    final rpcId = await _tryInsertVentaWithItemsRpc(
      ventaPayload: ventaPayload,
      itemsNormalized: itemsNormalized,
    );
    if (rpcId != null) return rpcId;

    final docRes = await _insertVentaReturningWithCompatibility(ventaPayload);
    final docId = docRes['id']?.toString();
    if (docId == null) {
      throw Exception('Response vacío al insertar documento');
    }
    await _insertVentaItemsBestEffort(docId, itemsNormalized);
    return docId;
  }

  Future<String?> _tryInsertVentaWithItemsRpc({
    required Map<String, dynamic> ventaPayload,
    required List<Map<String, dynamic>> itemsNormalized,
  }) async {
    try {
      final params = {
        'p_correlativo': ventaPayload['correlativo'],
        'p_serie': ventaPayload['serie'],
        'p_tipo_comprobante_cod': ventaPayload['tipo_comprobante_cod'],
        'p_items': ventaPayload['items'],
        'p_items_norm': itemsNormalized,
        'p_total': ventaPayload['total'],
        'p_subtotal': ventaPayload['subtotal'],
        'p_operacion_gravada': ventaPayload['operacion_gravada'],
        'p_igv': ventaPayload['igv'],
        'p_nombre_cliente': ventaPayload['nombre_cliente'],
        'p_dni_cliente': ventaPayload['dni_cliente'] ??
            ventaPayload['dni_ruc'] ??
            ventaPayload['documento_cliente'],
        'p_alias_vendedor': ventaPayload['alias_vendedor'],
        'p_metodo_pago': ventaPayload['metodo_pago'],
        'p_despachado': ventaPayload['despachado'] ?? false,
        'p_order_list_id': ventaPayload['order_list_id'],
      };

      final res = await _client
          .rpc('insert_venta_with_items', params: params)
          .timeout(const Duration(seconds: 30));
      if (res == null) return null;
      if (res is String) return res;
      if (res is Map && res['id'] != null) return res['id'].toString();
      return res.toString();
    } on PostgrestException catch (e) {
      RegistroApp.warning(
        'RPC insert_venta_with_items no disponible: ${e.message}',
        tag: 'WATERFALL',
      );
      return null;
    } catch (e) {
      RegistroApp.warning(
        'RPC insert_venta_with_items falló: $e',
        tag: 'WATERFALL',
      );
      return null;
    }
  }

  Future<Map<String, dynamic>> _insertVentaReturningWithCompatibility(
    Map<String, dynamic> payload,
  ) async {
    var workingPayload = Map<String, dynamic>.from(payload);
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        return await _client
            .from('ventas')
            .insert(workingPayload)
            .select('id, correlativo')
            .single()
            .timeout(const Duration(seconds: 30));
      } on PostgrestException catch (e) {
        final next = VentasPayloadMapper.nextVentaPayloadForCompatibility(
          workingPayload,
          e,
        );
        if (next == null) rethrow;
        workingPayload = next;
      }
    }
    throw Exception('No se pudo insertar venta por compatibilidad de columnas');
  }

  Future<void> _insertVentaItemsBestEffort(
    String ventaId,
    List<Map<String, dynamic>> itemsNormalized,
  ) async {
    for (final itemData in itemsNormalized) {
      try {
        await _client
            .from('venta_items')
            .insert({
              'venta_id': ventaId,
              'producto_id': itemData['producto_id'],
              'presentacion_id': itemData['presentacion_id'],
              'cantidad': itemData['cantidad'],
              'precio_unitario': itemData['precio_unitario'],
              'subtotal': itemData['subtotal'],
              'precio_override': itemData['precio_override'],
            })
            .timeout(const Duration(seconds: 15));
      } catch (itemErr) {
        RegistroApp.warning(
          'No se pudo insertar item en venta_items (venta principal OK): $itemErr',
          tag: 'WATERFALL',
        );
      }
    }
  }
}
