part of '../servicio_supabase.dart';

List<Map<String, dynamic>> _itemsForVentaItemsFromVenta(Venta venta) {
  return venta.items
      .map((i) => {
            'producto_id': i.producto.id,
            'presentacion_id': i.presentacion.id,
            'cantidad': i.cantidad,
            'precio_unitario': i.precioActual,
            'subtotal': i.subtotal,
            'precio_override': i.manualPriceOverride,
          })
      .toList(growable: false);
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

    final res = await ServicioSupabase.client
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

Future<void> _insertVentaItemsBestEffort(
  String ventaId,
  List<Map<String, dynamic>> itemsNormalized,
) async {
  for (final itemData in itemsNormalized) {
    try {
      await ServicioSupabase.client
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

Future<String> _insertVentaWithItemsBestEffort({
  required Map<String, dynamic> ventaPayload,
  required List<Map<String, dynamic>> itemsNormalized,
}) async {
  final rpcId = await _tryInsertVentaWithItemsRpc(
    ventaPayload: ventaPayload,
    itemsNormalized: itemsNormalized,
  );
  if (rpcId != null) return rpcId;

  final docRes =
      await ServicioSupabase._insertVentaReturningWithCompatibility(ventaPayload);
  final docId = docRes['id']?.toString();
  if (docId == null) {
    throw Exception('Response vacío al insertar documento');
  }
  await _insertVentaItemsBestEffort(docId, itemsNormalized);
  return docId;
}

Future<Venta?> _registrarVenta({
  required List<ItemCarrito> items,
  required double total,
  required String alias,
  required String metodoPago,
  required String tipoDocumento,
  String? dniRuc,
  String? nombreCliente,
}) async {
  try {
    final itemsData = items
        .map((i) => {
              'sku': i.producto.skuCode.isNotEmpty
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

    // Calcular impuestos usando tasa de configuración (redondeo 2d)
    final ivaRate = await ServicioConfiguracion.obtenerIGVActual();
    final desglose = UtilFiscal.calcularDesglose(total, tasa: ivaRate);
    final base = desglose.$1;
    final igvValue = desglose.$2;

    final response = await ServicioSupabase.client
        .from('ventas')
        .insert({
          'correlativo': null, // Asignación automática en Servidor (SUNAT V2)
          'serie': 'B001',
          'tipo_comprobante_cod': tipoDocumento == 'BOLETA' ? '03' : '01',
          'items': itemsData,
          'total': total,
          'subtotal': base,
          'operacion_gravada': base,
          'igv': igvValue,
          'alias_vendedor': alias,
          'metodo_pago': metodoPago,
          'tipo_documento': tipoDocumento,
          'dni_ruc': dniRuc,
          'nombre_cliente': nombreCliente,
          'estado_sunat': 'EMITIDO',
        })
        .select('id, created_at, correlativo, operacion_gravada, igv, total, serie')
        .single();

    RegistroApp.info(
        'Venta registrada: ${response['correlativo']} total=S/$total',
        tag: 'VENTAS');

    // Devolvemos el modelo hidratado con el correlativo real de la DB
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

Future<bool> _anularVentaEnNube({
  required String correlativo,
  required String motivo,
  required String aliasUsuario,
}) async {
  try {
    final res = await ServicioSupabase.client
        .rpc('anular_venta_con_reversion', params: {
          'p_correlativo': correlativo.trim(),
          'p_motivo': motivo.trim(),
          'p_alias_usuario': aliasUsuario.trim(),
          'p_motivo_cod': '01',
        })
        .timeout(const Duration(seconds: 20));
    if (res is Map && res['ok'] == true) {
      return true;
    }
    return false;
  } catch (e) {
    RegistroApp.error('Error anulando venta con reversión en nube', tag: 'VENTAS', error: e);
    return false;
  }
}

final _uuidRegex = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

bool _isValidUuid(String? value) =>
    value != null && _uuidRegex.hasMatch(value.trim());

String _resolverIdempotencyKey(Venta venta) {
  final existing = venta.idempotencyKey?.trim();
  if (_isValidUuid(existing)) return existing!;
  final seed = (venta.correlativo ?? venta.id).trim();
  final bytes = List<int>.from(md5.convert(utf8.encode(seed)).bytes);
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
      '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

String _mapSunatTipoCod(TipoComprobante tipo) {
  switch (tipo) {
    case TipoComprobante.factura:
      return '01';
    case TipoComprobante.notaVenta:
      return 'NV';
    case TipoComprobante.boleta:
      return '03';
  }
}

String _mapMetodoPagoSql(MetodoPago metodo) {
  switch (metodo) {
    case MetodoPago.yapePlin:
      return 'yape';
    case MetodoPago.tarjeta:
      return 'tarjeta';
    case MetodoPago.efectivo:
      return 'efectivo';
  }
}

Map<String, dynamic> _buildVentaPayloadV2(Venta venta) {
  final sunatCod = _mapSunatTipoCod(venta.tipoComprobante);
  final orderUuid = _isValidUuid(venta.orderListId) ? venta.orderListId : null;
  final docIdUuid = _isValidUuid(venta.id) ? venta.id : null;
  return {
    if (docIdUuid != null) 'id': docIdUuid,
    'correlativo': venta.correlativo ?? venta.id,
    'serie': venta.serie,
    'fecha': venta.fecha.toIso8601String(),
    'total': venta.total,
    'subtotal': venta.operacionGravada,
    'operacion_gravada': venta.operacionGravada,
    'igv': venta.igv,
    'metodo_pago': _mapMetodoPagoSql(venta.metodoPago),
    'documento_cliente': venta.documentoCliente,
    'nombre_cliente': venta.nombreCliente,
    if (venta.aliasVendedor != null) 'alias_vendedor': venta.aliasVendedor,
    'tipo_comprobante_cod': sunatCod,
    'sunat_tipo_cod': sunatCod,
    'estado_sunat': sunatCod == 'NV' ? 'no_aplica' : 'pendiente',
    'despachado': venta.despachado,
    if (orderUuid != null) 'order_list_id': orderUuid,
    'client_created_at': venta.fecha.toIso8601String(),
  };
}

List<Map<String, dynamic>> _buildItemsPayloadV2(Venta venta) {
  return venta.items.map((i) {
    final prodId = int.tryParse(i.producto.id.trim());
    final baseSinIgv = i.afectacionIgv == '10' ? i.subtotal / 1.18 : i.subtotal;
    final igvItem = double.parse((i.subtotal - baseSinIgv).toStringAsFixed(2));
    return {
      'producto_id': prodId,
      'presentacion_id': i.presentacion.id,
      'cantidad': i.cantidad,
      'factor_conversion': i.presentacion.conversionFactor,
      'precio_unitario': i.precioActual,
      'precio_lista': i.presentacion.getPriceByType('NORMAL'),
      'precio_override': i.manualPriceOverride,
      'subtotal': i.subtotal,
      'afectacion_igv': i.afectacionIgv,
      'igv_item': igvItem,
      'producto_nombre_snapshot': i.producto.nombre,
    };
  }).toList(growable: false);
}

List<Map<String, dynamic>> _buildPagosPayloadV2(Venta venta) {
  if (venta.total <= 0) return const [];
  return [
    {'metodo': _mapMetodoPagoSql(venta.metodoPago), 'monto': venta.total},
  ];
}

String? _extractVentaIdFromV2Response(dynamic res) {
  if (res is Map && res['venta_id'] != null) return res['venta_id'].toString();
  if (res is String && res.isNotEmpty) return res;
  return res?.toString();
}

bool _isMissingRpcError(PostgrestException e) {
  if (e.code == 'PGRST202' || e.code == '42883') return true;
  return e.message.contains('registrar_venta_v2') &&
      e.message.contains('Could not find the function');
}

Future<(bool success, String? docId)> _fallbackLegacyWaterfall(
  Venta venta,
) async {
  final itemsData = venta.items
      .map((i) => {
            'sku': i.producto.id,
            'nombre': i.producto.nombre,
            'marca': i.producto.marca,
            'cantidad': i.cantidad,
            'presentacion_id': i.presentacion.id,
            'presentacion_nombre': i.presentacion.name,
            'unidades_totales': i.unidadesTotales,
            'precio': i.precioActual,
          })
      .toList();
  final docData = {
    'correlativo': venta.correlativo ?? venta.id,
    'serie': venta.serie,
    'tipo_comprobante_cod': _mapSunatTipoCod(venta.tipoComprobante),
    'items': itemsData,
    'nombre_cliente': venta.nombreCliente,
    'dni_cliente': venta.documentoCliente,
    if (_isValidUuid(venta.orderListId)) 'order_list_id': venta.orderListId,
    'operacion_gravada': venta.operacionGravada,
    'subtotal': venta.operacionGravada,
    'igv': venta.igv,
    'total': venta.total,
    'metodo_pago': venta.metodoPago.name.toUpperCase(),
    'despachado': venta.despachado,
  };
  final docId = await _insertVentaWithItemsBestEffort(
    ventaPayload: docData,
    itemsNormalized: _itemsForVentaItemsFromVenta(venta),
  );
  return (true, docId);
}

Future<(bool success, String? docId)> _insertarVentaWaterfall(
  Venta venta,
) async {
  try {
    if (!await _checkConectividad()) {
      RegistroApp.warning(
        'Sin conexión. Venta será guardada offline.',
        tag: 'WATERFALL',
      );
      return (false, null);
    }
    final res = await ServicioSupabase.client
        .rpc('registrar_venta_v2', params: {
          'p_idempotency_key': _resolverIdempotencyKey(venta),
          'p_venta': _buildVentaPayloadV2(venta),
          'p_items': _buildItemsPayloadV2(venta),
          'p_pagos': _buildPagosPayloadV2(venta),
          'p_permitir_sin_stock': true,
        })
        .timeout(const Duration(seconds: 30));
    final docId = _extractVentaIdFromV2Response(res);
    RegistroApp.info(
      'Venta guardada en Supabase: $docId | Total: S/.${venta.total.toStringAsFixed(2)}',
      tag: 'WATERFALL',
    );
    return (true, docId);
  } on PostgrestException catch (e) {
    if (_isMissingRpcError(e)) return _fallbackLegacyWaterfall(venta);
    RegistroApp.error(
      'Error PostgreSQL al guardar venta: ${e.message}',
      tag: 'WATERFALL',
      error: e,
    );
    return (false, e.message);
  } on TimeoutException {
    RegistroApp.warning(
      'Timeout guardando en Supabase. Fallback a SQLite.',
      tag: 'WATERFALL',
    );
    return (false, null);
  } on SocketException {
    RegistroApp.warning(
      'Red no disponible guardando en Supabase. Fallback a SQLite.',
      tag: 'WATERFALL',
    );
    return (false, null);
  } catch (e, st) {
    RegistroApp.error(
      'Error inesperado en Waterfall sync',
      tag: 'WATERFALL',
      error: e,
      stackTrace: st,
    );
    return (false, null);
  }
}

Future<bool> _checkConectividad() async {
  try {
    await ServicioSupabase.client
        .from('perfiles')
        .select('id')
        .limit(1)
        .maybeSingle()
        .timeout(const Duration(seconds: 4));
    return true;
  } on PostgrestException {
    // El servidor respondió (aunque haya restricciones RLS).
    return true;
  } on TimeoutException {
    return false;
  } on SocketException {
    return false;
  } catch (_) {
    return false;
  }
}

Future<bool> _tieneConexionRemota() async => _checkConectividad();
