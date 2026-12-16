part of 'package:bipenc/servicios/servicio_db_local.dart';

class RepositorioProductosLocal {
  static Future<void> upsertProducto(Producto producto) async {
    final db = await ServicioDbLocal.database;
    await db.transaction((txn) async {
      String skuPrincipal = producto.skuCode.isNotEmpty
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

      await txn.delete('presentaciones',
          where: 'producto_id = ?', whereArgs: [producto.id]);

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

  static Future<void> upsertProductos(List<Producto> productos) async {
    final db = await ServicioDbLocal.database;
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

        batch.delete('presentaciones',
            where: 'producto_id = ?', whereArgs: [p.id]);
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

  static Future<List<Producto>> buscarLocal(String query) async {
    final db = await ServicioDbLocal.database;
    final rawQuery = query.trim().toLowerCase();
    if (rawQuery.isEmpty) {
      final rows = await db.query(
        'productos_cache',
        orderBy: 'contador_ventas DESC, nombre ASC',
        limit: 200,
      );
      final productos = <Producto>[];
      for (final row in rows) {
        final id = row['id'] as String;
        final presRows = await db
            .query('presentaciones', where: 'producto_id = ?', whereArgs: [id]);
        productos.add(_mapToProducto(row, presRows));
      }
      return productos;
    }
    final q = '%$rawQuery%';
    final rows = await db.query(
      'productos_cache',
      where:
          "LOWER(nombre) LIKE ? OR LOWER(marca) LIKE ? OR LOWER(sku) LIKE ? OR LOWER(categoria) LIKE ? OR LOWER(id) LIKE ? OR LOWER(COALESCE(caja_contenedor, '')) LIKE ? OR LOWER(COALESCE(campana_temporada, '')) LIKE ? OR LOWER(COALESCE(piso_almacen, '')) LIKE ?",
      whereArgs: [q, q, q, q, q, q, q, q],
      orderBy: 'contador_ventas DESC',
    );

    List<Producto> productos = [];
    for (final row in rows) {
      final id = row['id'] as String;
      final presRows = await db
          .query('presentaciones', where: 'producto_id = ?', whereArgs: [id]);
      productos.add(_mapToProducto(row, presRows));
    }
    return productos;
  }

  static Future<List<Producto>> obtenerTop10() async {
    final db = await ServicioDbLocal.database;
    final rows = await db.query(
      'productos_cache',
      orderBy: 'contador_ventas DESC, ultima_venta_at DESC, creado_at DESC',
      limit: 10,
    );

    List<Producto> productos = [];
    for (final row in rows) {
      final id = row['id'] as String;
      final presRows = await db
          .query('presentaciones', where: 'producto_id = ?', whereArgs: [id]);
      productos.add(_mapToProducto(row, presRows));
    }
    return productos;
  }

  static Future<Producto?> getProductoById(String id) async {
    final db = await ServicioDbLocal.database;
    final rows = await db.query('productos_cache',
        where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    final row = rows.first;
    final presRows = await db
        .query('presentaciones', where: 'producto_id = ?', whereArgs: [id]);
    return _mapToProducto(row, presRows);
  }

  static Future<List<Producto>> buscarPorCodigoBarras(String codigo) async {
    final db = await ServicioDbLocal.database;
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
      final prodRows = await db.query(
        'productos_cache',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (prodRows.isNotEmpty) {
        final presRows = await db.query(
          'presentaciones',
          where: 'producto_id = ?',
          whereArgs: [id],
        );
        productos.add(_mapToProducto(prodRows.first, presRows));
      }
    }
    return productos;
  }

  static Future<void> vincularCodigoLocal(
    String codigo,
    String productoId, {
    String? variante,
  }) async {
    final db = await ServicioDbLocal.database;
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
        conflictAlgorithm: ConflictAlgorithm.ignore);
    RegistroApp.info('[BarcodeLink] Vinculado: $codigo → $productoId',
        tag: 'POS');
  }

  static Future<void> desvincularCodigoLocal(
    String codigo,
    String productoId,
  ) async {
    final db = await ServicioDbLocal.database;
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
        conflictAlgorithm: ConflictAlgorithm.ignore);
    RegistroApp.info('[BarcodeLink] Desvinculado: $codigo ↛ $productoId',
        tag: 'POS');
  }

  static Future<List<Map<String, dynamic>>> getVinculosPorCodigo(
      String codigo) async {
    final db = await ServicioDbLocal.database;
    return db.query('producto_codigos',
        where: 'codigo_barras = ?', whereArgs: [codigo.trim()]);
  }

  static Future<void> registrarVentaLocal(List<ItemCarrito> items) async {
    final db = await ServicioDbLocal.database;
    final batch = db.batch();
    final now = DateTime.now().toIso8601String();

    for (final item in items) {
      batch.rawUpdate('''
        UPDATE productos_cache 
        SET contador_ventas = contador_ventas + 1, 
            ultima_venta_at = ?
        WHERE id = ?
      ''', [now, item.producto.id]);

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
          'mensaje': 'Venta registrada localmente'
        }),
        'created_at': now,
        'intentos': 0,
        'sincronizado': 0,
      });
    }
    await batch.commit(noResult: true);
  }

  static Future<int> contarProductos() async {
    final db = await ServicioDbLocal.database;
    final result =
        await db.rawQuery('SELECT COUNT(*) as total FROM productos_cache');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  static Future<void> seedIfEmpty() async {
    final count = await contarProductos();
    if (count > 0) return;

    RegistroApp.info('Sembrando catálogo inicial...', tag: 'LOCAL_DB');
    final productos = _seedProducts();
    await upsertProductos(productos);
  }

  static Future<void> eliminarProducto(String id, {String? sku}) async {
    final db = await ServicioDbLocal.database;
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

  static Future<void> eliminarProductoLocal(String id) async {
    final db = await ServicioDbLocal.database;
    await db.delete('productos_cache', where: 'id = ?', whereArgs: [id]);
  }

  static List<Producto> _seedProducts() {
    return [];
  }

  static Producto _mapToProducto(
      Map<String, dynamic> row, List<Map<String, dynamic>> presRows) {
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

  /// Fraccionamiento (Paquetes Abiertos)
  /// - Si la presentación solicitada no tiene stock, intenta abrir una mayor.
  /// - Todo ocurre dentro de una transacción para mantener atomicidad.
  static Future<void> descontarStockConFraccionamiento({
    required String depositoId,
    required String productoId,
    required String presentacionId,
    int cantidad = 1,
  }) async {
    final db = await ServicioDbLocal.database;
    await db.transaction((txn) async {
      await descontarStockConFraccionamientoTxn(
        txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId,
        cantidad: cantidad,
      );
    });
  }

  /// Versión transaccional para ejecutar dentro de la transacción de guardado de venta
  static Future<void> descontarStockConFraccionamientoTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    int cantidad = 1,
  }) async {
    await _asegurarStockParaVentaTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presentacionId,
      cantidad: cantidad,
    );
    await _aplicarDeltaStockTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presentacionId,
      delta: -cantidad,
    );
  }

  static Future<void> _asegurarStockParaVentaTxn(DatabaseExecutor txn,
      {required String depositoId,
      required String productoId,
      required String presentacionId,
      required int cantidad}) async {
    final factorTarget = await _obtenerFactorPresentacionTxn(
        txn, productoId, presentacionId);
    while (await _stockInsuficienteTxn(txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId,
        cantidad: cantidad)) {
      await _abrirUnPaqueteParaPresentacionTxn(txn,
          depositoId: depositoId,
          productoId: productoId,
          presTargetId: presentacionId,
          factorTarget: factorTarget);
    }
  }

  static Future<bool> _stockInsuficienteTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    required int cantidad,
  }) async {
    final disponible = await _obtenerStockTxn(txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId);
    return disponible < cantidad;
  }

  static Future<void> _abrirUnPaqueteParaPresentacionTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presTargetId,
    required int factorTarget,
  }) async {
    final mayor = await _buscarPresentacionMayorConStockTxn(txn,
        depositoId: depositoId,
        productoId: productoId,
        factorMinimo: factorTarget);
    if (mayor == null) throw StateError('Stock insuficiente');
    await _abrirPaqueteDesdeMayorTxn(txn,
        depositoId: depositoId,
        productoId: productoId,
        presMayorId: mayor.$1,
        factorMayor: mayor.$2,
        presTargetId: presTargetId,
        factorTarget: factorTarget);
  }

  static Future<int> _obtenerFactorPresentacionTxn(
    DatabaseExecutor txn,
    String productoId,
    String presentacionId,
  ) async {
    final rows = await txn.query(
      'presentaciones',
      columns: ['factor'],
      where: 'producto_id = ? AND id = ?',
      whereArgs: [productoId, presentacionId],
      limit: 1,
    );
    if (rows.isEmpty) return 1;
    return ((rows.first['factor'] ?? 1) as num).toInt().clamp(1, 1000000);
  }

  static Future<int> _obtenerStockTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
  }) async {
    final rows = await txn.query(
      'stock_depositos',
      columns: ['cantidad'],
      where: 'deposito_id = ? AND producto_id = ? AND presentacion_id = ?',
      whereArgs: [depositoId, productoId, presentacionId],
      limit: 1,
    );
    return rows.isEmpty ? 0 : ((rows.first['cantidad'] ?? 0) as num).toInt();
  }

  static Future<void> _aplicarDeltaStockTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    required int delta,
  }) async {
    final actual = await _obtenerStockTxn(txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId);
    final nuevo = actual + delta;
    if (nuevo < 0) throw StateError('Stock insuficiente');
    await _setStockTxn(txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId,
        cantidad: nuevo);
  }

  static Future<void> _setStockTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    required int cantidad,
  }) async {
    await txn.insert('stock_depositos', {
      'deposito_id': depositoId,
      'producto_id': productoId,
      'presentacion_id': presentacionId,
      'cantidad': cantidad,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<(String, int)?> _buscarPresentacionMayorConStockTxn(
      DatabaseExecutor txn,
      {required String depositoId,
      required String productoId,
      required int factorMinimo}) async {
    final rows = await txn.rawQuery(
      'SELECT p.id AS pres_id, p.factor AS factor '
      'FROM presentaciones p '
      'JOIN stock_depositos s '
      'ON s.deposito_id = ? AND s.producto_id = p.producto_id AND s.presentacion_id = p.id '
      'WHERE p.producto_id = ? AND p.factor > ? AND s.cantidad > 0 '
      'ORDER BY p.factor ASC LIMIT 1',
      [depositoId, productoId, factorMinimo],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return (row['pres_id'].toString(), ((row['factor'] ?? 1) as num).toInt());
  }

  static Future<void> _abrirPaqueteDesdeMayorTxn(DatabaseExecutor txn,
      {required String depositoId,
      required String productoId,
      required String presMayorId,
      required int factorMayor,
      required String presTargetId,
      required int factorTarget}) async {
    final unidades = _calcularUnidadesFraccionadas(factorMayor, factorTarget);
    await _moverStockPorAperturaTxn(txn, depositoId: depositoId, productoId: productoId, presMayorId: presMayorId, presTargetId: presTargetId, unidades: unidades);
    await _registrarPaqueteAbiertoTxn(txn, depositoId: depositoId, productoId: productoId, presMayorId: presMayorId, presTargetId: presTargetId, factorMayor: factorMayor, factorTarget: factorTarget, unidades: unidades);
    _logAperturaPaquete(depositoId: depositoId, presMayorId: presMayorId, presTargetId: presTargetId, unidades: unidades);
  }

  static int _calcularUnidadesFraccionadas(int factorMayor, int factorTarget) {
    final ratio = factorTarget <= 0 ? 0 : (factorMayor / factorTarget).floor();
    if (ratio <= 0) throw StateError('Factor inválido para fraccionamiento');
    return ratio;
  }

  static Future<void> _moverStockPorAperturaTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presMayorId,
    required String presTargetId,
    required int unidades,
  }) async {
    await _aplicarDeltaStockTxn(txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presMayorId,
        delta: -1);
    await _aplicarDeltaStockTxn(txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presTargetId,
        delta: unidades);
  }

  static void _logAperturaPaquete({
    required String depositoId,
    required String presMayorId,
    required String presTargetId,
    required int unidades,
  }) {
    RegistroApp.info(
      '[Fraccionamiento] 1 x $presMayorId → +$unidades x $presTargetId ($depositoId)',
      tag: 'INVENTARIO',
    );
  }

  static Future<void> _registrarPaqueteAbiertoTxn(DatabaseExecutor txn,
      {required String depositoId,
      required String productoId,
      required String presMayorId,
      required String presTargetId,
      required int factorMayor,
      required int factorTarget,
      required int unidades}) async {
    await txn.insert('paquetes_abiertos', {
      'deposito_id': depositoId,
      'producto_id': productoId,
      'presentacion_origen_id': presMayorId,
      'presentacion_destino_id': presTargetId,
      'unidades_generadas': unidades,
      'unidades_restantes': unidades,
      'factor_origen': factorMayor,
      'factor_destino': factorTarget,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<int> obtenerStockLocal(String productId) async {
    return 0;
  }

  static Future<void> decrementarStockConVersioning(
      String productId, int cantidad) async {
    return;
  }

  static Future<List<Producto>> obtenerProductosModificadosLocalmente() async {
    final db = await ServicioDbLocal.database;
    final rows = await db.query('productos_cache', where: 'local_version > 0');

    List<Producto> productos = [];
    for (final row in rows) {
      final id = row['id'] as String;
      final presRows = await db
          .query('presentaciones', where: 'producto_id = ?', whereArgs: [id]);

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
  static Future<List<Producto>> obtenerTodosLosProductos() async {
    final db = await ServicioDbLocal.database;
    final rows = await db.query('productos_cache');

    List<Producto> productos = [];
    for (final row in rows) {
      final id = row['id'] as String;
      final presRows = await db
          .query('presentaciones', where: 'producto_id = ?', whereArgs: [id]);
      productos.add(_mapToProducto(row, presRows));
    }
    return productos;
  }
}
