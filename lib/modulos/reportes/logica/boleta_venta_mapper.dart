import 'dart:convert';

import 'package:bipenc/datos/logica/calculador_fiscal.dart';

import '../../../datos/modelos/venta.dart';
import '../../../modulos/caja/proveedor_caja.dart';
import '../../../servicios/servicio_configuracion.dart';
import '../../../servicios/servicio_db_local.dart';
import '../../../utilidades/registro_app.dart';

/// Mapeador de filas locales o remotas del historial hacia entidades [Venta].
abstract final class BoletaVentaMapper {
  /// Convierte una fila [row] del historial y su mapa [sunatMap] en una [Venta].
  static Future<Venta> mapearDesdeFila(
    Map<String, dynamic> row, {
    required Map<String, Map<String, dynamic>> sunatMap,
  }) async {
    final items = await _cargarItemsVenta(row);
    final total = ((row['total'] ?? 0) as num).toDouble();
    final ivaRate = await ServicioConfiguracion.obtenerIGVActual();
    final desglose = CalculadorFiscal.desglosar(total, tasa: ivaRate);
    final subtotal = _parsearMonto(row['subtotal'], desglose.operacionGravada);
    final igv = _parsearMonto(row['igv'], desglose.igv);
    final correlativo = row['correlativo']?.toString();
    final sunatInfo =
        correlativo != null ? sunatMap[correlativo.trim()] : null;
    final doc = (row['documento_cliente'] ?? '').toString();

    return Venta(
      id: correlativo?.isNotEmpty == true ? correlativo! : row['id'].toString(),
      correlativo: correlativo,
      fecha: DateTime.tryParse((row['creado_at'] ?? '').toString()) ??
          DateTime.now(),
      tipoComprobante: _resolverTipoComprobante(correlativo),
      documentoCliente: doc.isNotEmpty ? doc : '00000000',
      nombreCliente: row['nombre_cliente']?.toString(),
      operacionGravada: subtotal,
      igv: igv,
      total: total,
      metodoPago: _resolverMetodoPago(row['metodo_pago']),
      montoRecibido: total,
      vuelto: 0,
      items: items,
      dbId: row['id'] as int?,
      despachado: (row['despachado'] ?? 0) == 1,
      synced: (row['sincronizado'] ?? 0) == 1,
      hashCpb: sunatInfo?['sunat_hash']?.toString(),
    );
  }

  static Future<List<ItemCarrito>> _cargarItemsVenta(
    Map<String, dynamic> row,
  ) async {
    final ventaId = row['id'] as int?;
    if (ventaId != null) {
      final locales = await _cargarItemsDesdeTablaLocal(ventaId);
      if (locales.isNotEmpty) return locales;
    }
    return _parsearItemsDesdeJson((row['items_json'] ?? '[]').toString());
  }

  static Future<List<ItemCarrito>> _cargarItemsDesdeTablaLocal(
    int ventaId,
  ) async {
    try {
      final itemRows = await ServicioDbLocal.obtenerItemsDeVenta(ventaId);
      return itemRows.map((r) => ItemCarrito.fromLocalMap(r)).toList();
    } catch (e) {
      RegistroApp.warn(
        'Error cargando items desde tabla venta_items: $e',
        tag: 'BOLETAS',
      );
      return const [];
    }
  }

  static List<ItemCarrito> _parsearItemsDesdeJson(String rawItems) {
    final decoded = jsonDecode(rawItems);
    if (decoded is! List) return [];
    final items = <ItemCarrito>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final item = _construirItemDesdeMap(raw);
      if (item != null) items.add(item);
    }
    return items;
  }

  static ItemCarrito? _construirItemDesdeMap(Map raw) {
    try {
      final mapa =
          raw is Map<String, dynamic> ? raw : Map<String, dynamic>.from(raw);
      return ItemCarrito.fromJson(mapa);
    } catch (e) {
      RegistroApp.warn(
        'Item inválido en items_json de boleta: $e',
        tag: 'BOLETAS',
      );
      return null;
    }
  }

  static double _parsearMonto(dynamic raw, double fallback) {
    if (raw == null) return fallback;
    return double.tryParse(raw.toString()) ?? fallback;
  }

  static TipoComprobante _resolverTipoComprobante(String? correlativo) {
    final corrUpper = (correlativo ?? '').toUpperCase();
    if (corrUpper.startsWith('NV')) return TipoComprobante.notaVenta;
    if (corrUpper.startsWith('F')) return TipoComprobante.factura;
    return TipoComprobante.boleta;
  }

  static MetodoPago _resolverMetodoPago(dynamic raw) {
    final nombre = raw?.toString().toUpperCase() ?? 'EFECTIVO';
    return MetodoPago.values.firstWhere(
      (e) => e.name.toUpperCase() == nombre,
      orElse: () => MetodoPago.efectivo,
    );
  }
}
