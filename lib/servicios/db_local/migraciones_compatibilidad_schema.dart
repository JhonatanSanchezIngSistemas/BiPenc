import 'package:sqflite/sqflite.dart';
import '../../utilidades/registro_app.dart';

/// Garantiza compatibilidad incremental de columnas y tablas al abrir SQLite.
class MigracionesCompatibilidadSchema {
  /// Crea una instancia del verificador de compatibilidad de esquema.
  const MigracionesCompatibilidadSchema();

  /// Asegura que existan columnas y tablas recientes sin destruir datos previos.
  Future<void> ensureSchemaCompatibility(Database db) async {
    await _ensureProductosColumns(db);
    await _ensureVentasColumns(db);
    await _ensureAuxTables(db);
    await _ensureVentaItemsColumns(db);
    await _ensureExtraVentasColumns(db);
    await _ensureV22PlusTables(db);
  }

  Future<void> _ensureColumn(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final exists = cols.any((c) => c['name'] == column);
    if (exists) return;
    try {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
      RegistroApp.warning(
        'Esquema auto-corregido: $table.$column agregado',
        tag: 'LOCAL_DB',
      );
    } catch (e, st) {
      RegistroApp.debug(
        'No se pudo agregar columna $table.$column ($e)',
        tag: 'LOCAL_DB',
      );
      RegistroApp.warn(
        'Detalle error migración',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _ensureProductosColumns(Database db) async {
    await _ensureColumn(db, 'productos_cache', 'last_sync_timestamp', 'TEXT');
    await _ensureColumn(
      db,
      'productos_cache',
      'local_version',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(db, 'productos_cache', 'sync_hash', 'TEXT');
    await _ensureColumn(db, 'productos_cache', 'piso_almacen', 'TEXT');
    await _ensureColumn(db, 'productos_cache', 'caja_contenedor', 'TEXT');
    await _ensureColumn(db, 'productos_cache', 'campana_temporada', 'TEXT');
    await _ensureColumn(
      db,
      'productos_cache',
      'stock_actual',
      'INTEGER NOT NULL DEFAULT 0',
    );
  }

  Future<void> _ensureVentasColumns(Database db) async {
    await _ensureColumn(
      db,
      'ventas_pendientes',
      'anulado',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(db, 'ventas_pendientes', 'anulado_motivo', 'TEXT');
    await _ensureColumn(db, 'ventas_pendientes', 'anulado_at', 'TEXT');
    await _ensureColumn(db, 'ventas_pendientes', 'anulado_por', 'TEXT');
    await _ensureColumn(db, 'ventas_pendientes', 'idempotency_key', 'TEXT');
  }

  Future<void> _ensureVentaItemsColumns(Database db) async {
    await _ensureColumn(db, 'venta_items', 'producto_nombre', 'TEXT');
    await _ensureColumn(db, 'venta_items', 'sku', 'TEXT');
    await _ensureColumn(db, 'venta_items', 'presentacion_id', 'TEXT');
    await _ensureColumn(db, 'venta_items', 'presentacion_nombre', 'TEXT');
  }

  Future<void> _ensureExtraVentasColumns(Database db) async {
    await _ensureColumn(db, 'ventas_pendientes', 'order_list_id', 'TEXT');
    await _ensureColumn(
      db,
      'ventas_pendientes',
      'documento_cliente_hash',
      'TEXT',
    );
  }

  Future<void> _ensureAuxTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS document_cache (
        numero TEXT PRIMARY KEY,
        tipo TEXT NOT NULL,
        nombre TEXT NOT NULL,
        direccion TEXT,
        cached_at INTEGER NOT NULL,
        expires_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        accion TEXT NOT NULL,
        usuario TEXT,
        detalle TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS empresa_config (
        id INTEGER PRIMARY KEY DEFAULT 1,
        logo_url TEXT,
        ruc TEXT,
        razon_social TEXT,
        direccion TEXT,
        telefono TEXT,
        ticket_header TEXT,
        ticket_footer TEXT,
        pdf_terminos TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS clientes_cache (
        numero TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        direccion TEXT,
        tipo TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS config_correlativos (
        tipo_documento TEXT NOT NULL,
        serie TEXT NOT NULL,
        ultimo_numero INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (tipo_documento, serie)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS caja_turnos (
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
  }

  Future<void> _ensureV22PlusTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS producto_codigos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        codigo_barras TEXT NOT NULL,
        producto_id TEXT NOT NULL,
        descripcion_variante TEXT,
        creado_en TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_pc_barcode_producto ON producto_codigos(codigo_barras, producto_id)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS monitoreo_api (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        metodo TEXT NOT NULL,
        latencia REAL NOT NULL,
        exito INTEGER NOT NULL,
        fecha TEXT NOT NULL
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
}
