import 'dart:convert';

/// Utilidad pura para normalizar y fusionar el historial de boletas/facturas
/// provenientes de SQLite local y Supabase remoto.
abstract final class BoletasHistorialMerger {
  /// Fusiona ventas [locales] y [remotos] deduplicando por `correlativo`
  /// (normalizado en mayúsculas). Si existe en nube, prevalecen los datos de nube
  /// (incluyendo estado SUNAT, hash, QR, anulado y alias de vendedor).
  static ({
    List<Map<String, dynamic>> ventas,
    Map<String, Map<String, dynamic>> sunatMap,
  }) fusionarHistorial({
    required List<Map<String, dynamic>> locales,
    required List<Map<String, dynamic>> remotos,
  }) {
    final porClave = <String, Map<String, dynamic>>{};
    final sunatMap = <String, Map<String, dynamic>>{};

    for (var i = 0; i < locales.length; i++) {
      final row = Map<String, dynamic>.from(locales[i]);
      final clave = _claveLocal(row, i);
      porClave[clave] = row;
    }

    for (var i = 0; i < remotos.length; i++) {
      final remoto = normalizarVentaRemota(remotos[i]);
      final clave = _claveRemota(remoto, i);
      final local = porClave[clave];
      porClave[clave] =
          local != null ? _combinarNubeSobreLocal(local, remoto) : remoto;
      _registrarSunatInfo(sunatMap, remoto);
    }

    final lista = porClave.values.toList()..sort(_compararFechaDesc);
    return (ventas: lista, sunatMap: sunatMap);
  }

  /// Normaliza una fila remota de `public.ventas` (con `venta_items`) al esquema
  /// esperado por `PantallaBoletas` y `_mapVenta`.
  static Map<String, dynamic> normalizarVentaRemota(Map<String, dynamic> raw) {
    final items = normalizarItemsRemotos(raw['venta_items']);
    final subtotal = raw['subtotal'] ?? raw['operacion_gravada'];
    return {
      'id': null,
      'venta_id_remoto': raw['id']?.toString(),
      'correlativo': (raw['correlativo'] ?? '').toString().trim(),
      'creado_at': (raw['created_at'] ?? raw['fecha'] ?? '').toString(),
      'total': _toDouble(raw['total']),
      'subtotal': subtotal != null ? _toDouble(subtotal) : null,
      'igv': raw['igv'] != null ? _toDouble(raw['igv']) : null,
      'documento_cliente': (raw['documento_cliente'] ?? '00000000').toString(),
      'nombre_cliente': raw['nombre_cliente']?.toString(),
      'metodo_pago': (raw['metodo_pago'] ?? 'EFECTIVO').toString(),
      'anulado': _toBoolInt(raw['anulado']),
      'despachado': _toBoolInt(raw['despachado']),
      'sincronizado': 1,
      'alias_vendedor': raw['alias_vendedor']?.toString(),
      'estado_sunat': raw['estado_sunat']?.toString(),
      'sunat_hash': raw['sunat_hash']?.toString(),
      'sunat_qr_string': raw['sunat_qr_string']?.toString(),
      'items_json': jsonEncode(items),
    };
  }

  /// Convierte `venta_items` remotos al formato compatible con `ItemCarrito.fromJson`.
  static List<Map<String, dynamic>> normalizarItemsRemotos(dynamic rawItems) {
    if (rawItems is! List) return const [];
    return rawItems
        .whereType<Map>()
        .map((it) => {
              'producto_id': (it['producto_id'] ?? '').toString(),
              'producto_nombre':
                  (it['producto_nombre_snapshot'] ?? 'PRODUCTO').toString(),
              'cantidad': it['cantidad'] ?? 1,
              'precio': _toDouble(it['precio_unitario']),
              'precio_normal': _toDouble(it['precio_unitario']),
              'subtotal': _toDouble(it['subtotal']),
              'presentacion_id': (it['presentacion_id'] ?? 'unid').toString(),
              'presentacion_nombre': 'Unitario',
            })
        .toList(growable: false);
  }

  static Map<String, dynamic> _combinarNubeSobreLocal(
    Map<String, dynamic> local,
    Map<String, dynamic> remoto,
  ) {
    final merged = Map<String, dynamic>.from(remoto);
    merged['id'] = local['id'];
    if ((merged['items_json'] ?? '[]') == '[]' &&
        (local['items_json']?.toString().isNotEmpty ?? false)) {
      merged['items_json'] = local['items_json'];
    }
    return merged;
  }

  static void _registrarSunatInfo(
    Map<String, Map<String, dynamic>> sunatMap,
    Map<String, dynamic> remoto,
  ) {
    final corr = (remoto['correlativo'] ?? '').toString().trim();
    if (corr.isEmpty) return;
    final estado = remoto['estado_sunat']?.toString();
    final hash = remoto['sunat_hash']?.toString();
    final qr = remoto['sunat_qr_string']?.toString();
    if (estado != null || hash != null || qr != null) {
      sunatMap[corr] = {
        'correlativo': corr,
        'estado_sunat': estado,
        'sunat_hash': hash,
        'sunat_qr_string': qr,
      };
    }
  }

  static String _claveLocal(Map<String, dynamic> row, int index) {
    final corr = (row['correlativo'] ?? '').toString().trim().toUpperCase();
    return corr.isNotEmpty ? corr : '__LOCAL_${row['id'] ?? index}';
  }

  static String _claveRemota(Map<String, dynamic> row, int index) {
    final corr = (row['correlativo'] ?? '').toString().trim().toUpperCase();
    return corr.isNotEmpty
        ? corr
        : '__REMOTO_${row['venta_id_remoto'] ?? index}';
  }

  static int _compararFechaDesc(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) {
    final fa = DateTime.tryParse((a['creado_at'] ?? '').toString()) ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final fb = DateTime.tryParse((b['creado_at'] ?? '').toString()) ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return fb.compareTo(fa);
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static int _toBoolInt(dynamic value) => value == true || value == 1 ? 1 : 0;
}
