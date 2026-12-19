import 'package:sqflite/sqflite.dart';

/// Definición de tablas e índices base de la base de datos local SQLite.
class MigracionesEsquemaBase {
  /// Crea una instancia del definidor de esquema base.
  const MigracionesEsquemaBase();

  /// Crea todas las tablas base requeridas en una instalación nueva.
  Future<void> createTables(Database db) async {
    await _createCatalogoTables(db);
    await _createVentasTables(db);
    await _createSoporteTables(db);
  }

  Future<void> _createCatalogoTables(Database db) async {
    await db.execute('''
      CREATE TABLE productos_cache (
        id TEXT PRIMARY KEY,
        sku TEXT,
        nombre TEXT NOT NULL,
        marca TEXT NOT NULL,
        categoria TEXT NOT NULL,
        imagen_url TEXT,
        estado TEXT NOT NULL DEFAULT 'VERIFICADO',
        precio_propuesto REAL DEFAULT 0.0,
        contador_ventas INTEGER NOT NULL DEFAULT 0,
        ultima_venta_at TEXT,
        creado_at TEXT NOT NULL,
        last_sync_timestamp TEXT,
        local_version INTEGER NOT NULL DEFAULT 0,
        sync_hash TEXT,
        piso_almacen TEXT,
        caja_contenedor TEXT,
        campana_temporada TEXT,
        stock_actual INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE presentaciones (
        id TEXT NOT NULL,
        producto_id TEXT NOT NULL,
        nombre TEXT NOT NULL,
        factor INTEGER NOT NULL,
        precio REAL NOT NULL,
        codigo_barras TEXT,
        PRIMARY KEY (id, producto_id),
        FOREIGN KEY (producto_id) REFERENCES productos_cache (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE stock_cache (
        producto_id TEXT PRIMARY KEY,
        cantidad INTEGER NOT NULL DEFAULT 0,
        sincronizado_at TEXT,
        FOREIGN KEY (producto_id) REFERENCES productos_cache(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_depositos (
        deposito_id TEXT NOT NULL,
        producto_id TEXT NOT NULL,
        presentacion_id TEXT NOT NULL,
        cantidad INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (deposito_id, producto_id, presentacion_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS paquetes_abiertos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        deposito_id TEXT NOT NULL,
        producto_id TEXT NOT NULL,
        presentacion_origen_id TEXT NOT NULL,
        presentacion_destino_id TEXT NOT NULL,
        unidades_generadas INTEGER NOT NULL,
        unidades_restantes INTEGER NOT NULL,
        factor_origen INTEGER NOT NULL,
        factor_destino INTEGER NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createVentasTables(Database db) async {
    await db.execute('''
      CREATE TABLE ventas_pendientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        items_json TEXT NOT NULL,
        total REAL NOT NULL,
        alias_vendedor TEXT NOT NULL,
        app_version TEXT,
        correlativo TEXT,
        creado_at TEXT NOT NULL,
        metodo_pago TEXT NOT NULL DEFAULT 'EFECTIVO',
        sincronizado INTEGER NOT NULL DEFAULT 0,
        despachado INTEGER NOT NULL DEFAULT 0,
        subtotal REAL,
        igv REAL,
        documento_cliente TEXT,
        documento_cliente_hash TEXT,
        nombre_cliente TEXT,
        estado TEXT DEFAULT 'PENDIENTE',
        estado_sunat TEXT DEFAULT 'PENDIENTE',
        error_msg TEXT,
        anulado INTEGER NOT NULL DEFAULT 0,
        anulado_motivo TEXT,
        anulado_at TEXT,
        anulado_por TEXT,
        idempotency_key TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE venta_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        venta_id INTEGER NOT NULL,
        producto_id TEXT NOT NULL,
        producto_nombre TEXT,
        sku TEXT,
        presentacion_id TEXT,
        presentacion_nombre TEXT,
        cantidad INTEGER NOT NULL,
        precio_unitario REAL NOT NULL,
        subtotal REAL NOT NULL,
        creado_at TEXT NOT NULL,
        FOREIGN KEY (venta_id) REFERENCES ventas_pendientes(id) 
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE caja_turnos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        abierto_at TEXT NOT NULL,
        cerrado_at TEXT,
        monto_apertura REAL NOT NULL DEFAULT 0,
        monto_cierre_real REAL,
        monto_teorico REAL,
        diferencia REAL,
        estado TEXT NOT NULL DEFAULT 'ABIERTO',
        abierto_por TEXT,
        cerrado_por TEXT,
        observaciones TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE movimientos_inventario (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        venta_id INTEGER,
        producto_id TEXT NOT NULL,
        cantidad REAL NOT NULL,
        tipo TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE config_correlativos (
        tipo_documento TEXT NOT NULL,
        serie TEXT NOT NULL,
        ultimo_numero INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (tipo_documento, serie)
      )
    ''');
  }

  Future<void> _createSoporteTables(Database db) async {
    await db.execute('''
      CREATE TABLE print_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bytes_hex TEXT NOT NULL,
        tipo_comprobante TEXT NOT NULL,
        venta_id TEXT NOT NULL,
        intentos INTEGER NOT NULL DEFAULT 0,
        creado_at TEXT NOT NULL,
        impreso INTEGER NOT NULL DEFAULT 0,
        error_msg TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue_v2 (
        id TEXT PRIMARY KEY,
        tabla TEXT NOT NULL,
        operacion TEXT NOT NULL,
        datos TEXT NOT NULL,
        created_at TEXT NOT NULL,
        intentos INTEGER DEFAULT 0,
        ultimo_intento TEXT,
        sincronizado INTEGER DEFAULT 0,
        error_mensaje TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE document_cache (
        numero TEXT PRIMARY KEY,
        tipo TEXT NOT NULL,
        nombre TEXT NOT NULL,
        direccion TEXT,
        cached_at INTEGER NOT NULL,
        expires_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE monitoreo_api (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        metodo TEXT NOT NULL,
        latencia REAL NOT NULL,
        exito INTEGER NOT NULL,
        fecha TEXT NOT NULL
      )
    ''');
  }

  /// Crea de forma idempotente todos los índices de rendimiento de la base local.
  Future<void> ensureIndexes(Database db) async {
    const indices = [
      'CREATE INDEX IF NOT EXISTS idx_productos_cache_sku ON productos_cache(sku)',
      'CREATE INDEX IF NOT EXISTS idx_productos_cache_nombre ON productos_cache(nombre)',
      'CREATE INDEX IF NOT EXISTS idx_productos_cache_marca ON productos_cache(marca)',
      'CREATE INDEX IF NOT EXISTS idx_productos_cache_categoria ON productos_cache(categoria)',
      'CREATE INDEX IF NOT EXISTS idx_productos_cache_local_version ON productos_cache(local_version)',
      'CREATE INDEX IF NOT EXISTS idx_presentaciones_producto_id ON presentaciones(producto_id)',
      'CREATE INDEX IF NOT EXISTS idx_presentaciones_codigo_barras ON presentaciones(codigo_barras)',
      'CREATE INDEX IF NOT EXISTS idx_ventas_correlativo ON ventas_pendientes(correlativo)',
      'CREATE INDEX IF NOT EXISTS idx_ventas_creado_at ON ventas_pendientes(creado_at)',
      'CREATE INDEX IF NOT EXISTS idx_ventas_estado_sync ON ventas_pendientes(estado, sincronizado)',
      'CREATE INDEX IF NOT EXISTS idx_ventas_anulado ON ventas_pendientes(anulado)',
      'CREATE INDEX IF NOT EXISTS idx_sync_v2_estado_intentos ON sync_queue_v2(sincronizado, intentos)',
      'CREATE INDEX IF NOT EXISTS idx_sync_v2_created_at ON sync_queue_v2(created_at)',
      'CREATE INDEX IF NOT EXISTS idx_caja_turnos_estado ON caja_turnos(estado)',
      'CREATE INDEX IF NOT EXISTS idx_caja_turnos_abierto_at ON caja_turnos(abierto_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_producto_codigos_barcode ON producto_codigos(codigo_barras)',
      'CREATE INDEX IF NOT EXISTS idx_document_cache_expires ON document_cache(expires_at)',
      'CREATE INDEX IF NOT EXISTS idx_audit_logs_created ON audit_logs(created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_clientes_cache_updated ON clientes_cache(updated_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_config_corr_tipo_serie ON config_correlativos(tipo_documento, serie)',
      'CREATE INDEX IF NOT EXISTS idx_stock_depositos_prod_pres ON stock_depositos(producto_id, presentacion_id)',
      'CREATE INDEX IF NOT EXISTS idx_paquetes_abiertos_fifo ON paquetes_abiertos(producto_id, deposito_id, created_at ASC)',
    ];
    for (final sql in indices) {
      await db.execute(sql);
    }
  }
}
