import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../datos/modelos/producto.dart';
import '../../utilidades/registro_app.dart';
import 'db_local_conexion.dart';
import 'repositorio_productos_consulta.dart';
import 'repositorio_stock_fraccionamiento.dart';

/// Repositorio local de catálogo: CRUD, códigos de barras, búsqueda y stock.
class RepositorioProductosLocal {
  final ProveedorDbLocal _obtenerDb;
  final RepositorioProductosConsulta _consulta;
  final RepositorioStockFraccionamiento _stock;

  /// Crea el repositorio de productos con sus colaboradores inyectados.
  RepositorioProductosLocal(
    this._obtenerDb, {
    RepositorioProductosConsulta? consulta,
    RepositorioStockFraccionamiento? stock,
  })  : _consulta = consulta ?? RepositorioProductosConsulta(_obtenerDb),
        _stock = stock ?? RepositorioStockFraccionamiento(_obtenerDb);

  /// Inserta o actualiza un producto y reemplaza sus presentaciones en transacción.
  Future<void> upsertProducto(Producto producto) async {
    final db = await _obtenerDb();
    await db.transaction((txn) async {
      final skuPrincipal = producto.skuCode.isNotEmpty
          ? producto.skuCode
          : (producto.presentaciones.isNotEmpty &&
                  producto.presentaciones.first.barcode != null
              ? producto.presentaciones.first.barcode!
              : producto.id);

      await txn.insert(
        'productos_cache',
        {
          'id': producto.id,
          'sku': skuPrincipal,
          'nombre': producto.nombre,
          'marca': producto.marca,
          'categoria': producto.categoria,
          'imagen_url': producto.imagenPath,
          'estado': producto.estado,
          'precio_propuesto': producto.precioPropuesto ?? 0.0,
          'creado_at': producto.updatedAt?.toIso8601String() ??
              DateTime.now().toIso8601String(),
          'last_sync_timestamp': producto.lastSyncTimestamp?.toIso8601String(),
          'local_version': producto.localVersion,
          'sync_hash': producto.syncHash,
          'piso_almacen': producto.pisoAlmacen,
          'caja_contenedor': producto.cajaContenedor,
          'campana_temporada': producto.campanaTemporada,
          'stock_actual': producto.stockActual,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.delete(
        'presentaciones',
        where: 'producto_id = ?',
        whereArgs: [producto.id],
      );

      if (producto.presentaciones.isNotEmpty) {
        for (final pres in producto.presentaciones) {
          await txn.insert('presentaciones', {
            'id': pres.id,
            'producto_id': producto.id,
            'nombre': pres.name,
            'factor': pres.conversionFactor.toInt(),
            'precio': pres.getPriceByType('NORMAL'),
            'codigo_barras': pres.barcode,
          });
        }
      } else if (producto.precioPropuesto != null &&
          producto.precioPropuesto! > 0) {
        await txn.insert('presentaciones', {
          'id': 'pres-${producto.id}-default',
          'producto_id': producto.id,
          'nombre': 'Unidad',
          'factor': 1,
          'precio': producto.precioPropuesto!,
          'codigo_barras': skuPrincipal,
        });
      }
    });
  }

  /// Inserta o actualiza en lote una lista de productos y sus presentaciones.
  Future<void> upsertProductos(List<Producto> productos) async {
    final db = await _obtenerDb();
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final p in productos) {
        batch.insert(
          'productos_cache',
          {
            'id': p.id,
            'sku': p.skuCode.isNotEmpty
                ? p.skuCode
                : (p.presentaciones.isNotEmpty
                    ? (p.presentaciones.first.barcode ?? p.id)
                    : p.id),
            'nombre': p.nombre,
            'marca': p.marca,
            'categoria': p.categoria,
            'imagen_url': p.imagenPath,
            'estado': p.estado,
            'precio_propuesto': p.precioPropuesto,
            'creado_at': p.updatedAt?.toIso8601String() ??
                DateTime.now().toIso8601String(),
            'last_sync_timestamp': p.lastSyncTimestamp?.toIso8601String(),
            'local_version': p.localVersion,
            'sync_hash': p.syncHash,
            'piso_almacen': p.pisoAlmacen,
            'caja_contenedor': p.cajaContenedor,
            'campana_temporada': p.campanaTemporada,
            'stock_actual': p.stockActual,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        batch.delete(
          'presentaciones',
          where: 'producto_id = ?',
          whereArgs: [p.id],
        );
        for (final pres in p.presentaciones) {
          batch.insert('presentaciones', {
            'id': pres.id,
            'producto_id': p.id,
            'nombre': pres.name,
            'factor': pres.conversionFactor,
            'precio': pres.getPriceByType('NORMAL'),
            'codigo_barras': pres.barcode,
          });
        }
      }
      await batch.commit(noResult: true);
    });
  }

  /// Vincula un código de barras a un producto y encola la operación en sync v2.
  Future<void> vincularCodigoLocal(
    String codigo,
    String productoId, {
    String? variante,
  }) async {
    final db = await _obtenerDb();
    final now = DateTime.now().toIso8601String();
    await db.insert(
      'producto_codigos',
      {
        'codigo_barras': codigo.trim(),
        'producto_id': productoId,
        'descripcion_variante': variante,
        'creado_en': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    final syncId =
        'vincular_${codigo}_${productoId}_${DateTime.now().millisecondsSinceEpoch}';
    await db.insert(
      'sync_queue_v2',
      {
        'id': syncId,
        'tabla': 'producto_codigos',
        'operacion': 'VINCULAR_CODIGO',
        'datos': jsonEncode({
          'codigo_barras': codigo.trim(),
          'producto_id': productoId,
          'descripcion_variante': variante,
        }),
        'created_at': now,
        'intentos': 0,
        'sincronizado': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    RegistroApp.info(
      '[BarcodeLink] Vinculado: $codigo → $productoId',
      tag: 'POS',
    );
  }

  /// Elimina el vínculo código-producto local y encola la baja en sync v2.
  Future<void> desvincularCodigoLocal(
    String codigo,
    String productoId,
  ) async {
    final db = await _obtenerDb();
    final now = DateTime.now().toIso8601String();
    await db.delete(
      'producto_codigos',
      where: 'codigo_barras = ? AND producto_id = ?',
      whereArgs: [codigo.trim(), productoId],
    );
    final syncId =
        'desvincular_${codigo}_${productoId}_${DateTime.now().millisecondsSinceEpoch}';
    await db.insert(
      'sync_queue_v2',
      {
        'id': syncId,
        'tabla': 'producto_codigos',
        'operacion': 'DESVINCULAR_CODIGO',
        'datos': jsonEncode({
          'codigo_barras': codigo.trim(),
          'producto_id': productoId,
        }),
        'created_at': now,
        'intentos': 0,
        'sincronizado': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    RegistroApp.info(
      '[BarcodeLink] Desvinculado: $codigo ↛ $productoId',
      tag: 'POS',
    );
  }

  /// Obtiene los vínculos locales registrados para [codigo].
  Future<List<Map<String, dynamic>>> getVinculosPorCodigo(String codigo) async {
    final db = await _obtenerDb();
    return db.query(
      'producto_codigos',
      where: 'codigo_barras = ?',
      whereArgs: [codigo.trim()],
    );
  }

  /// Incrementa contadores de venta local y encola eventos `SALE_EVENT`.
  Future<void> registrarVentaLocal(List<ItemCarrito> items) async {
    final db = await _obtenerDb();
    final batch = db.batch();
    final now = DateTime.now().toIso8601String();

    for (final item in items) {
      batch.rawUpdate(
        '''
        UPDATE productos_cache 
        SET contador_ventas = contador_ventas + 1, 
            ultima_venta_at = ?
        WHERE id = ?
        ''',
        [now, item.producto.id],
      );

      final syncId =
          'sale_ev_${item.producto.id}_${DateTime.now().millisecondsSinceEpoch}';
      batch.insert('sync_queue_v2', {
        'id': syncId,
        'tabla': 'productos',
        'operacion': 'SALE_EVENT',
        'datos': jsonEncode({
          'sku': item.producto.skuCode.isNotEmpty
              ? item.producto.skuCode
              : item.producto.id,
          'mensaje': 'Venta registrada localmente',
        }),
        'created_at': now,
        'intentos': 0,
        'sincronizado': 0,
      });
    }
    await batch.commit(noResult: true);
  }

  /// Siembra productos iniciales si el caché local está vacío.
  Future<void> seedIfEmpty() async {
    final count = await contarProductos();
    if (count > 0) return;

    RegistroApp.info('Sembrando catálogo inicial...', tag: 'LOCAL_DB');
    final productos = _seedProducts();
    await upsertProductos(productos);
  }

  /// Elimina un producto local y encola la operación `DELETE` en `sync_queue_v2`.
  Future<void> eliminarProducto(String id, {String? sku}) async {
    final db = await _obtenerDb();
    await db.transaction((txn) async {
      await txn.delete('productos_cache', where: 'id = ?', whereArgs: [id]);

      final syncId = 'del_prod_${DateTime.now().millisecondsSinceEpoch}';
      await txn.insert('sync_queue_v2', {
        'id': syncId,
        'tabla': 'productos',
        'operacion': 'DELETE',
        'datos': jsonEncode({
          'id': id,
          'sku': (sku != null && sku.trim().isNotEmpty) ? sku : id,
        }),
        'created_at': DateTime.now().toIso8601String(),
        'intentos': 0,
        'sincronizado': 0,
      });
    });
  }

  /// Elimina un producto únicamente del caché SQLite local.
  Future<void> eliminarProductoLocal(String id) async {
    final db = await _obtenerDb();
    await db.delete('productos_cache', where: 'id = ?', whereArgs: [id]);
  }

  List<Producto> _seedProducts() => [];

  /// Delegación de búsqueda local al repositorio de consulta.
  Future<List<Producto>> buscarLocal(String query) =>
      _consulta.buscarLocal(query);

  /// Delegación de top 10 al repositorio de consulta.
  Future<List<Producto>> obtenerTop10() => _consulta.obtenerTop10();

  /// Delegación de lectura por id al repositorio de consulta.
  Future<Producto?> getProductoById(String id) => _consulta.getProductoById(id);

  /// Delegación de búsqueda por código de barras al repositorio de consulta.
  Future<List<Producto>> buscarPorCodigoBarras(String codigo) =>
      _consulta.buscarPorCodigoBarras(codigo);

  /// Delegación de conteo total al repositorio de consulta.
  Future<int> contarProductos() => _consulta.contarProductos();

  /// Delegación de productos modificados al repositorio de consulta.
  Future<List<Producto>> obtenerProductosModificadosLocalmente() =>
      _consulta.obtenerProductosModificadosLocalmente();

  /// Delegación de listado completo al repositorio de consulta.
  Future<List<Producto>> listarTodosLosProductos() =>
      _consulta.obtenerTodosLosProductos();

  /// Delegación de descuento de stock con fraccionamiento.
  Future<void> descontarStockConFraccionamiento({
    required String depositoId,
    required String productoId,
    required String presentacionId,
    int cantidad = 1,
  }) =>
      _stock.descontarStockConFraccionamiento(
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId,
        cantidad: cantidad,
      );

  /// Delegación transaccional de descuento de stock con fraccionamiento.
  Future<void> descontarStockConFraccionamientoTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    int cantidad = 1,
  }) =>
      _stock.descontarStockConFraccionamientoTxn(
        txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId,
        cantidad: cantidad,
      );

  /// Delegación de lectura de stock local legacy.
  Future<int> obtenerStockLocal(String productId) =>
      _stock.obtenerStockLocal(productId);

  /// Delegación de decremento de stock versionado legacy.
  Future<void> decrementarStockConVersioning(String productId, int cantidad) =>
      _stock.decrementarStockConVersioning(productId, cantidad);

  /// Atajo estático compatible con llamadores existentes.
  static Future<List<Producto>> obtenerTodosLosProductos() {
    return RepositorioProductosLocal(DbLocalConexion.obtenerDatabase)
        .listarTodosLosProductos();
  }
}
