import 'package:sqflite/sqflite.dart';
import '../../datos/modelos/presentacion.dart';
import '../../datos/modelos/producto.dart';
import '../servicio_backend.dart';
import 'db_local_conexion.dart';

/// Repositorio de solo lectura y mapeo local para el catálogo de productos.
class RepositorioProductosConsulta {
  final ProveedorDbLocal _obtenerDb;

  /// Crea el repositorio de consultas recibiendo el proveedor SQLite.
  const RepositorioProductosConsulta(this._obtenerDb);

  /// Busca productos por nombre, marca, SKU, categoría, id o ubicación.
  Future<List<Producto>> buscarLocal(String query) async {
    final db = await _obtenerDb();
    final rawQuery = query.trim().toLowerCase();
    if (rawQuery.isEmpty) {
      final rows = await db.query(
        'productos_cache',
        orderBy: 'contador_ventas DESC, nombre ASC',
        limit: 200,
      );
      return _hidratarProductos(db, rows);
    }
    final q = '%$rawQuery%';
    final rows = await db.query(
      'productos_cache',
      where:
          "LOWER(nombre) LIKE ? OR LOWER(marca) LIKE ? OR LOWER(sku) LIKE ? OR LOWER(categoria) LIKE ? OR LOWER(id) LIKE ? OR LOWER(COALESCE(caja_contenedor, '')) LIKE ? OR LOWER(COALESCE(campana_temporada, '')) LIKE ? OR LOWER(COALESCE(piso_almacen, '')) LIKE ?",
      whereArgs: [q, q, q, q, q, q, q, q],
      orderBy: 'contador_ventas DESC',
    );
    return _hidratarProductos(db, rows);
  }

  /// Devuelve los 10 productos más vendidos/recientes del caché local.
  Future<List<Producto>> obtenerTop10() async {
    final db = await _obtenerDb();
    final rows = await db.query(
      'productos_cache',
      orderBy: 'contador_ventas DESC, ultima_venta_at DESC, creado_at DESC',
      limit: 10,
    );
    return _hidratarProductos(db, rows);
  }

  /// Obtiene un producto por su identificador o `null` si no existe.
  Future<Producto?> getProductoById(String id) async {
    final db = await _obtenerDb();
    final rows = await db.query(
      'productos_cache',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final presRows = await db.query(
      'presentaciones',
      where: 'producto_id = ?',
      whereArgs: [id],
    );
    return mapToProducto(rows.first, presRows);
  }

  /// Busca productos asociados a un código de barras en vínculo o presentaciones.
  Future<List<Producto>> buscarPorCodigoBarras(String codigo) async {
    final db = await _obtenerDb();
    final normalized = codigo.trim();
    if (normalized.isEmpty) return [];

    final bridgeRows = await db.query(
      'producto_codigos',
      where: 'codigo_barras = ?',
      whereArgs: [normalized],
    );

    final productIds = <String>{};
    for (final r in bridgeRows) {
      final id = r['producto_id'] as String?;
      if (id != null && id.isNotEmpty) productIds.add(id);
    }

    if (productIds.isEmpty) {
      final presRows = await db.query(
        'presentaciones',
        where: 'codigo_barras = ?',
        whereArgs: [normalized],
      );
      for (final r in presRows) {
        final id = r['producto_id'] as String?;
        if (id != null && id.isNotEmpty) productIds.add(id);
      }
    }

    final productos = <Producto>[];
    for (final id in productIds) {
      final producto = await getProductoById(id);
      if (producto != null) productos.add(producto);
    }
    return productos;
  }

  /// Devuelve el total de productos almacenados en `productos_cache`.
  Future<int> contarProductos() async {
    final db = await _obtenerDb();
    final result = await db.rawQuery(
      'SELECT COUNT(*) as total FROM productos_cache',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Lista los productos con cambios locales pendientes (`local_version > 0`).
  Future<List<Producto>> obtenerProductosModificadosLocalmente() async {
    final db = await _obtenerDb();
    final rows = await db.query('productos_cache', where: 'local_version > 0');

    final productos = <Producto>[];
    for (final row in rows) {
      final id = row['id'] as String;
      final presRows = await db.query(
        'presentaciones',
        where: 'producto_id = ?',
        whereArgs: [id],
      );

      final mappedPres = presRows
          .map((p) => {
                'id': p['id'],
                'nombre': p['nombre'],
                'factor': p['factor'],
                'precio': p['precio'],
                'codigo_barras': p['codigo_barras'],
              })
          .toList();

      final fullData = Map<String, dynamic>.from(row);
      fullData['presentaciones'] = mappedPres;

      productos.add(ServicioBackend.mapToProducto(fullData));
    }
    return productos;
  }

  /// Obtiene el listado completo de productos en el caché SQLite local.
  Future<List<Producto>> obtenerTodosLosProductos() async {
    final db = await _obtenerDb();
    final rows = await db.query('productos_cache');
    return _hidratarProductos(db, rows);
  }

  Future<List<Producto>> _hidratarProductos(
    Database db,
    List<Map<String, Object?>> rows,
  ) async {
    final productos = <Producto>[];
    for (final row in rows) {
      final id = row['id'] as String;
      final presRows = await db.query(
        'presentaciones',
        where: 'producto_id = ?',
        whereArgs: [id],
      );
      productos.add(mapToProducto(row, presRows));
    }
    return productos;
  }

  /// Convierte una fila de `productos_cache` y sus presentaciones en [Producto].
  Producto mapToProducto(
    Map<String, dynamic> row,
    List<Map<String, dynamic>> presRows,
  ) {
    final presentations = presRows
        .map((p) => Presentacion.fromJson({
              'id': p['id'],
              'skuCode': p['codigo_barras'] ?? '',
              'name': p['nombre'],
              'conversionFactor': (p['factor'] ?? 1).toDouble(),
              'barcode': p['codigo_barras'],
              'prices': [
                {'type': 'NORMAL', 'amount': p['precio']}
              ],
            }))
        .toList();

    return Producto(
      id: row['id'] as String,
      skuCode: row['sku'] as String? ?? row['id'] as String,
      nombre: row['nombre'] as String,
      marca: row['marca'] as String,
      categoria: row['categoria'] as String,
      presentaciones: presentations,
      imagenPath: row['imagen_url'] as String?,
      estado: row['estado'] as String? ?? 'VERIFICADO',
      precioPropuesto: (row['precio_propuesto'] ?? 0.0).toDouble(),
      pisoAlmacen: row['piso_almacen'] as String?,
      cajaContenedor: row['caja_contenedor'] as String?,
      campanaTemporada: row['campana_temporada'] as String?,
      stockActual: (row['stock_actual'] as int?) ?? 0,
      updatedAt: row['creado_at'] != null
          ? DateTime.tryParse(row['creado_at'] as String)
          : null,
    );
  }
}
