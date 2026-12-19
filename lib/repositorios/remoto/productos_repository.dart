import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/repositorios/remoto/categorias_remoto_helper.dart';
import 'package:bipenc/repositorios/remoto/producto_remoto_mapper.dart';
import 'package:bipenc/utilidades/registro_app.dart';

typedef ProductosRpcInvoker = Future<dynamic> Function(
  String functionName,
  Map<String, dynamic> parameters,
);

class ResultadoBusquedaProductos {
  const ResultadoBusquedaProductos({
    this.productos = const [],
    this.facetasCategoria = const {},
  });

  final List<Producto> productos;
  final Map<String, int> facetasCategoria;
}

/// Contrato remoto para operaciones de catálogo de productos y categorías.
abstract interface class ProductosRemotoRepository {
  Future<bool> upsertProducto(
    Producto p, {
    bool isUpdate = false,
    required String userRol,
    required String userAlias,
  });

  Future<List<Producto>> buscarProductos(String query);
  Future<ResultadoBusquedaProductos> buscarProductosHibrido({
    required String query,
    String? categoria,
    bool soloStock = false,
    int limit = 50,
  });
  Future<List<Producto>> buscarPorCodigoRemoto(String codigo);
  Future<bool> vincularCodigoRemoto(
      String codigo, String productoSku, String? variante);
  Future<bool> desvincularCodigoRemoto(String codigo, String productoSku);
  Future<List<Producto>> obtenerProductosParaAuditoria();
  Future<bool> aprobarProducto(String sku, double pBase, double pMayorista);
  Future<DateTime?> obtenerUltimaActualizacionProductos();
  Future<List<String>> obtenerCategorias();
  Future<void> agregarCategoria(String nombre);
  Future<bool> eliminarCategoriaSiNoEstaEnUso(String nombre);
  Producto mapToProducto(Map<String, dynamic> data);
}

/// Implementación Supabase de [ProductosRemotoRepository].
class SupabaseProductosRepository implements ProductosRemotoRepository {
  SupabaseProductosRepository({
    SupabaseClient? client,
    SupabaseClient Function()? clientProvider,
    ProductosRpcInvoker? rpcInvoker,
  })  : _clientProvider = clientProvider ??
            (client != null ? () => client : () => Supabase.instance.client),
        _rpcInvoker = rpcInvoker;

  final SupabaseClient Function() _clientProvider;
  final ProductosRpcInvoker? _rpcInvoker;
  late final CategoriasRemotoHelper _categorias =
      CategoriasRemotoHelper(_clientProvider);

  SupabaseClient get _client => _clientProvider();

  @override
  Future<bool> upsertProducto(
    Producto p, {
    bool isUpdate = false,
    required String userRol,
    required String userAlias,
  }) async {
    final bool isAdmin = userRol == 'ADMIN' || userRol == 'SERVER';
    final normalizedSku =
        p.skuCode.trim().isNotEmpty ? p.skuCode.trim().toUpperCase() : p.id;
    try {
      final numericId = int.tryParse(p.id.trim());
      final Map<String, dynamic> data = {
        if (numericId != null) 'id': numericId,
        'sku': normalizedSku,
        'nombre': p.nombre,
        'marca': p.marca,
        'categoria': p.categoria,
        'presentaciones':
            p.presentaciones.map((pres) => pres.toJson()).toList(),
        'precio': p.precioBase,
        'precio_base': p.precioBase,
        'precio_docena': p.precioMayorista > 0 ? p.precioMayorista : null,
        'precio_mayorista': p.precioMayorista,
        'precio_caja_12': p.getPrecioPresentacion('c12'),
        'precio_caja_72': p.getPrecioPresentacion('c72'),
        'precio_especial': p.getPrecioPresentacion('espe'),
        'imagen_url': p.imagenPath,
        'creado_por': userAlias,
        'descripcion': p.descripcion,
        'updated_at': DateTime.now().toIso8601String(),
        'estado': isAdmin
            ? 'VERIFICADO'
            : (p.precioBase > 0 ? 'VERIFICADO' : 'PENDIENTE'),
        'disponible': p.precioBase > 0,
        'piso_almacen': p.pisoAlmacen,
        'caja_contenedor': p.cajaContenedor,
        'campana_temporada': p.campanaTemporada,
        'stock_actual': p.stockActual,
      };

      if (isUpdate) {
        final query = _client.from('productos').update(data);
        if (numericId != null) {
          await query.eq('id', numericId);
        } else {
          await query.eq('sku', normalizedSku);
        }
      } else {
        await _client.from('productos').insert(data);
      }

      RegistroApp.info(
        'Producto ${isUpdate ? "actualizado" : "creado"}: $normalizedSku',
        tag: 'PRODUCTOS',
      );
      return true;
    } catch (e) {
      RegistroApp.error('Error en upsert de producto',
          tag: 'PRODUCTOS', error: e);
      return false;
    }
  }

  @override
  Future<List<Producto>> buscarProductos(String query) async =>
      (await buscarProductosHibrido(query: query)).productos;

  @override
  Future<ResultadoBusquedaProductos> buscarProductosHibrido({
    required String query,
    String? categoria,
    bool soloStock = false,
    int limit = 50,
  }) async {
    final normalizedQuery = query.trim();
    final normalizedCategory = categoria?.trim();
    if (normalizedQuery.isEmpty) return const ResultadoBusquedaProductos();
    _validarBusqueda(normalizedQuery, normalizedCategory, limit);
    try {
      final response = await _invocarBusqueda(
        _parametrosBusqueda(
          normalizedQuery,
          normalizedCategory,
          soloStock,
          limit,
        ),
      );
      return _mapearResultadoBusqueda(response);
    } catch (e) {
      RegistroApp.error(
        'Error en RPC de búsqueda híbrida de productos',
        tag: 'PRODUCTOS',
        error: e,
      );
      return const ResultadoBusquedaProductos();
    }
  }

  void _validarBusqueda(String query, String? categoria, int limit) {
    if (query.length > 80) {
      throw ArgumentError.value(query, 'query', 'Máximo 80 caracteres');
    }
    if ((categoria?.length ?? 0) > 100) {
      throw ArgumentError.value(
          categoria, 'categoria', 'Máximo 100 caracteres');
    }
    if (limit < 1 || limit > 100) {
      throw ArgumentError.value(limit, 'limit', 'Debe estar entre 1 y 100');
    }
  }

  Map<String, dynamic> _parametrosBusqueda(
    String query,
    String? categoria,
    bool soloStock,
    int limit,
  ) =>
      {
        'p_query': query,
        'p_categoria': categoria?.isEmpty == true ? null : categoria,
        'p_solo_stock': soloStock,
        'p_limit': limit,
      };

  Future<dynamic> _invocarBusqueda(Map<String, dynamic> parameters) =>
      _rpcInvoker == null
          ? _client.rpc('buscar_productos_hibrido', params: parameters)
          : _rpcInvoker('buscar_productos_hibrido', parameters);

  ResultadoBusquedaProductos _mapearResultadoBusqueda(dynamic response) {
    final envelopeRows = response is List ? response : [response];
    if (envelopeRows.isEmpty) return const ResultadoBusquedaProductos();
    final envelope = _asMap(envelopeRows.first);
    final products = _mapearProductos(envelope['productos']);
    final facets = _mapearFacetas(envelope['facetas_categoria']);
    return ResultadoBusquedaProductos(
      productos: products,
      facetasCategoria: Map.unmodifiable(facets),
    );
  }

  List<Producto> _mapearProductos(dynamic rows) => _asList(rows)
      .map((row) => mapToProducto(_asMap(row)))
      .toList(growable: false);

  Map<String, int> _mapearFacetas(dynamic value) {
    final facets = _asMap(value);
    return {
      for (final entry in facets.entries)
        entry.key: entry.value is num
            ? (entry.value as num).toInt()
            : int.tryParse(entry.value.toString()) ?? 0,
    };
  }

  Map<String, dynamic> _asMap(dynamic value) {
    final decoded = value is String ? jsonDecode(value) : value;
    if (decoded is! Map) {
      throw const FormatException('Respuesta de búsqueda inválida');
    }
    return Map<String, dynamic>.from(decoded);
  }

  List<dynamic> _asList(dynamic value) {
    final decoded = value is String ? jsonDecode(value) : value;
    if (decoded is! List) {
      throw const FormatException('Lista de productos inválida');
    }
    return decoded;
  }

  @override
  Future<List<Producto>> buscarPorCodigoRemoto(String codigo) async {
    try {
      final rows = await _client
          .from('producto_codigos')
          .select('producto_sku')
          .eq('codigo_barras', codigo.trim())
          .limit(500);
      final skus = (rows as List)
          .map((r) => r['producto_sku']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      if (skus.isEmpty) return [];
      final productoRows = await _client
          .from('productos')
          .select(kProductosSelectCols)
          .inFilter('sku', skus)
          .limit(500);
      return (productoRows as List)
          .map<Producto>((d) => mapToProducto(d as Map<String, dynamic>))
          .toList();
    } catch (e) {
      RegistroApp.error('Error buscando por código remoto',
          tag: 'BARCODE', error: e);
      return [];
    }
  }

  @override
  Future<bool> vincularCodigoRemoto(
    String codigo,
    String productoSku,
    String? variante,
  ) async {
    try {
      await _client.from('producto_codigos').upsert({
        'codigo_barras': codigo.trim(),
        'producto_sku': productoSku,
        'descripcion_variante': variante,
      }, onConflict: 'codigo_barras,producto_sku');
      RegistroApp.info('[Remoto] Vinculado: $codigo → $productoSku',
          tag: 'BARCODE');
      return true;
    } catch (e) {
      RegistroApp.error('Error vinculando código remoto',
          tag: 'BARCODE', error: e);
      return false;
    }
  }

  @override
  Future<bool> desvincularCodigoRemoto(
      String codigo, String productoSku) async {
    try {
      await _client
          .from('producto_codigos')
          .delete()
          .eq('codigo_barras', codigo.trim())
          .eq('producto_sku', productoSku);
      RegistroApp.info('[Remoto] Desvinculado: $codigo ↛ $productoSku',
          tag: 'BARCODE');
      return true;
    } catch (e) {
      RegistroApp.error('Error desvinculando código remoto',
          tag: 'BARCODE', error: e);
      return false;
    }
  }

  @override
  Future<List<Producto>> obtenerProductosParaAuditoria() async {
    try {
      final response = await _client
          .from('productos')
          .select(kProductosSelectCols)
          .eq('estado', 'PENDIENTE')
          .order('updated_at', ascending: false)
          .limit(100);

      return (response as List)
          .map<Producto>((d) => mapToProducto(d as Map<String, dynamic>))
          .toList();
    } catch (e) {
      RegistroApp.error('Error en auditoría', tag: 'PRODUCTOS', error: e);
      return [];
    }
  }

  @override
  Future<bool> aprobarProducto(
    String sku,
    double pBase,
    double pMayorista,
  ) async {
    try {
      await _client.from('productos').update({
        'precio_base': pBase,
        'precio_mayorista': pMayorista,
        'precio_propuesto': null,
        'precio_mayorista_propuesto': null,
        'estado': 'VERIFICADO',
      }).eq('sku', sku);
      return true;
    } catch (e) {
      RegistroApp.error('Error aprobando producto', tag: 'PRODUCTOS', error: e);
      return false;
    }
  }

  @override
  Future<DateTime?> obtenerUltimaActualizacionProductos() async {
    try {
      final row = await _client
          .from('productos')
          .select('updated_at')
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (row == null) return null;
      return DateTime.tryParse(row['updated_at']?.toString() ?? '');
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo leer updated_at productos',
        tag: 'SYNC',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  @override
  Future<List<String>> obtenerCategorias() => _categorias.obtenerCategorias();

  @override
  Future<void> agregarCategoria(String nombre) =>
      _categorias.agregarCategoria(nombre);

  @override
  Future<bool> eliminarCategoriaSiNoEstaEnUso(String nombre) =>
      _categorias.eliminarCategoriaSiNoEstaEnUso(nombre);

  @override
  Producto mapToProducto(Map<String, dynamic> data) => mapRowToProducto(data);
}
