import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../datos/modelos/cliente.dart';
import '../../../datos/modelos/presentacion.dart';
import '../../../modulos/caja/proveedor_caja.dart';
import '../../../servicios/servicio_backend.dart';
import '../../../servicios/servicio_db_local.dart';
import '../../../utilidades/registro_app.dart';

/// Helper para reabrir una Nota de Venta (NV) en el módulo de Caja.
abstract final class BoletaNvEdicionHelper {
  /// Reconstruye los [ItemCarrito] de una NV a partir de memoria, SQLite o JSON.
  static Future<List<ItemCarrito>> reconstruirItemsParaCaja(
    Map<String, dynamic> row,
  ) async {
    final rawItems = await _extraerRawItemsDeRow(row);
    final resultado = <ItemCarrito>[];
    for (var i = 0; i < rawItems.length; i++) {
      final item = await _construirItemCarritoSeguro(rawItems[i], i);
      if (item != null) resultado.add(item);
    }
    return resultado;
  }

  /// Anula la NV local (y nube best-effort) para permitir su reedición en Caja.
  static Future<bool> anularNvParaEdicion(
    Map<String, dynamic> row,
    String correlativo,
  ) async {
    const motivo = 'Reabierta para edición en Caja';
    final alias = await ServicioBackend.obtenerAliasVendedorActual();
    final ventaId = row['id'] as int?;
    if (ventaId != null) {
      final localOk = await ServicioDbLocal.anularVentaLocal(
        ventaId: ventaId,
        motivo: motivo,
        aliasUsuario: alias,
      );
      if (!localOk) return false;
      await ServicioDbLocal.logAudit(
        accion: 'EDITAR_NV_EN_CAJA',
        usuario: alias,
        detalle: 'ID=$ventaId correlativo=$correlativo motivo=$motivo',
      );
    }
    if (correlativo.isNotEmpty) {
      await _anularNvRemotaBestEffort(correlativo, motivo, alias);
    }
    return true;
  }

  /// Carga los [items] y el cliente de [row] en [ProveedorCaja] y navega a `/pos`.
  static void cargarItemsYIrACaja(
    BuildContext context,
    Map<String, dynamic> row,
    List<ItemCarrito> items,
  ) {
    final caja = context.read<ProveedorCaja>();
    caja.vaciarCarrito();
    caja.items.addAll(items);
    final doc = (row['documento_cliente'] ?? '').toString().trim();
    final nombre = (row['nombre_cliente'] ?? '').toString().trim();
    final docLimpio = doc == '00000000' ? '' : doc;
    if (docLimpio.isNotEmpty || nombre.isNotEmpty) {
      caja.setCliente(Cliente(nombre: nombre, documento: docLimpio));
    }
    caja.cambiarCarrito(caja.activeCartIndex);
    context.go('/pos');
  }

  static Future<void> _anularNvRemotaBestEffort(
    String correlativo,
    String motivo,
    String alias,
  ) async {
    try {
      await ServicioBackend.anularVentaEnNube(
        correlativo: correlativo,
        motivo: motivo,
        aliasUsuario: alias,
      );
    } catch (e) {
      RegistroApp.warn(
        'Anulación remota best-effort falló para NV $correlativo: $e',
        tag: 'BOLETAS',
      );
    }
  }

  static Future<List<Map<String, dynamic>>> _extraerRawItemsDeRow(
    Map<String, dynamic> row,
  ) async {
    final desdeItems = _decodificarListaItems(row['items']);
    if (desdeItems.isNotEmpty) return desdeItems;
    final ventaId = row['id'] as int?;
    if (ventaId != null) {
      try {
        final locales = await ServicioDbLocal.obtenerItemsDeVenta(ventaId);
        if (locales.isNotEmpty) return locales;
      } catch (e) {
        RegistroApp.warn(
          'Error leyendo venta_items para NV $ventaId: $e',
          tag: 'BOLETAS',
        );
      }
    }
    return _decodificarListaItems(row['items_json']);
  }

  static List<Map<String, dynamic>> _decodificarListaItems(dynamic fuente) {
    if (fuente == null) return const [];
    dynamic decoded = fuente;
    if (fuente is String) {
      if (fuente.trim().isEmpty) return const [];
      try {
        decoded = jsonDecode(fuente);
      } catch (e) {
        RegistroApp.warn('Error decodificando items de NV: $e', tag: 'BOLETAS');
        return const [];
      }
    }
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList(growable: false);
  }

  static Future<ItemCarrito?> _construirItemCarritoSeguro(
    Map<String, dynamic> raw,
    int idx,
  ) async {
    final prodId = _primerTexto(raw, ['producto_id', 'id', 'sku_code', 'sku']);
    final nombre = _primerTexto(
      raw,
      ['producto_nombre', 'nombre', 'productoName', 'name'],
      fallback: 'Producto',
    );
    final presId = _primerTexto(raw, ['presentacion_id'], fallback: 'unid');
    final presNombre = _primerTexto(
      raw,
      ['presentacion_nombre', 'presentacion', 'presentation_name'],
      fallback: 'Unitario',
    );
    final cantidadFinal = _parseCantidad(raw['cantidad']);
    final precioOverride = _parseDoubleNullable(raw['precio_override']);
    final precioFinal = precioOverride ??
        _parseDoubleItem(
          raw['precio_unitario'] ??
              raw['precio_normal'] ??
              raw['precio'] ??
              raw['price'],
        );
    final afectacionIgv = (raw['afectacion_igv'] ?? '10').toString();

    final catalogoProd = await _buscarProductoCatalogoSeguro(prodId);
    if (catalogoProd != null) {
      return _crearItemDesdeCatalogo(
        producto: catalogoProd,
        presId: presId,
        cantidad: cantidadFinal,
        precioFinal: precioFinal,
        precioOverride: precioOverride,
        lockManual: raw['precio_lock_manual'] == true,
        afectacionIgv: afectacionIgv,
      );
    }
    return _crearItemGenericoNv(
      prodId: prodId,
      idx: idx,
      nombre: nombre,
      presNombre: presNombre,
      cantidad: cantidadFinal,
      precioFinal: precioFinal,
      afectacionIgv: afectacionIgv,
    );
  }

  static ItemCarrito _crearItemDesdeCatalogo({
    required Producto producto,
    required String presId,
    required int cantidad,
    required double precioFinal,
    required double? precioOverride,
    required bool lockManual,
    required String afectacionIgv,
  }) {
    final pres = producto.presentaciones.isNotEmpty
        ? producto.presentaciones.firstWhere(
            (p) => p.id == presId,
            orElse: () => producto.presentaciones.first,
          )
        : Presentacion.unit;
    final precioBase = pres.getPriceByType('NORMAL');
    final usaOverride = precioOverride != null ||
        (precioFinal > 0 && (precioFinal - precioBase).abs() > 0.009);
    return ItemCarrito(
      producto: producto,
      presentacion: pres,
      cantidad: cantidad,
      manualPriceOverride: usaOverride ? precioFinal : null,
      manualPriceLocked: lockManual || usaOverride,
      afectacionIgv: afectacionIgv,
    );
  }

  static ItemCarrito _crearItemGenericoNv({
    required String prodId,
    required int idx,
    required String nombre,
    required String presNombre,
    required int cantidad,
    required double precioFinal,
    required String afectacionIgv,
  }) {
    final sufijo = prodId.isNotEmpty
        ? prodId
        : '${DateTime.now().millisecondsSinceEpoch % 10000}-$idx';
    final genId = prodId.startsWith('GEN-') ? prodId : 'GEN-$sufijo';
    final genProd = Producto(
      id: genId,
      skuCode: genId,
      nombre: nombre.isEmpty ? 'Producto NV' : nombre,
      categoria: 'Otros',
      presentaciones: [
        Presentacion(
          id: 'unid',
          skuCode: genId,
          name: presNombre.isEmpty ? 'Unitario' : presNombre,
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: precioFinal)],
        ),
      ],
    );
    return ItemCarrito(
      producto: genProd,
      presentacion: genProd.presentaciones.first,
      cantidad: cantidad,
      manualPriceOverride: precioFinal,
      manualPriceLocked: true,
      afectacionIgv: afectacionIgv,
    );
  }

  static String _primerTexto(
    Map<String, dynamic> map,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final k in keys) {
      final val = map[k]?.toString().trim() ?? '';
      if (val.isNotEmpty) return val;
    }
    return fallback;
  }

  static Future<Producto?> _buscarProductoCatalogoSeguro(
    String productoId,
  ) async {
    if (productoId.isEmpty) return null;
    try {
      return await ServicioDbLocal.getProductoById(productoId);
    } catch (e) {
      RegistroApp.warn(
        'No se pudo consultar catálogo para $productoId: $e',
        tag: 'BOLETAS',
      );
      return null;
    }
  }

  static int _parseCantidad(dynamic raw) {
    final cantRaw = raw ?? 1;
    final cant =
        cantRaw is num ? cantRaw.toInt() : (int.tryParse('$cantRaw') ?? 1);
    return cant > 0 ? cant : 1;
  }

  static double _parseDoubleItem(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static double? _parseDoubleNullable(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
