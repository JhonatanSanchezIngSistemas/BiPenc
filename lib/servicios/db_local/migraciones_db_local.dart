import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../utilidades/registro_app.dart';
import 'cifrado_db_local.dart';
import 'migraciones_compatibilidad_schema.dart';
import 'migraciones_esquema_base.dart';
import 'migraciones_v23_sensible.dart';

/// Orquesta la inicialización, migraciones versionadas (v7..v25) y reset local.
class MigracionesDbLocal {
  final Future<Database> Function() _obtenerDb;
  final MigracionesEsquemaBase _esquemaBase;
  final MigracionesCompatibilidadSchema _compatibilidad;
  final MigracionesV23Sensible _v23Sensible;

  /// Crea el coordinador de migraciones recibiendo el proveedor de base de datos.
  MigracionesDbLocal(
    this._obtenerDb, {
    CifradoDbLocal cifrado = const CifradoDbLocal(),
    MigracionesEsquemaBase esquemaBase = const MigracionesEsquemaBase(),
    MigracionesCompatibilidadSchema compatibilidad =
        const MigracionesCompatibilidadSchema(),
    MigracionesV23Sensible? v23Sensible,
  })  : _esquemaBase = esquemaBase,
        _compatibilidad = compatibilidad,
        _v23Sensible = v23Sensible ?? MigracionesV23Sensible(cifrado: cifrado);

  /// Abre e inicializa la base local SQLite en versión 25 con migraciones.
  Future<Database> inicializar() async {
    final dbPath = p.join(await getDatabasesPath(), 'bipenc_local.db');
    return openDatabase(
      dbPath,
      version: 25,
      onOpen: (db) async {
        await ensureSchemaCompatibility(db);
        await ensureIndexes(db);
      },
      onUpgrade: _onUpgrade,
      onCreate: (db, version) async {
        await createTables(db);
        await ensureSchemaCompatibility(db);
        await ensureIndexes(db);
      },
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 7) {
      await db.execute('DROP TABLE IF EXISTS presentaciones');
      await db.execute('DROP TABLE IF EXISTS productos_cache');
      await createTables(db);
    }
    if (oldVersion == 7) {
      await db.execute(
        'ALTER TABLE ventas_pendientes ADD COLUMN despachado INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (oldVersion < 9) await _migrarV9(db);
    if (oldVersion < 10) await _migrarV10(db);
    if (oldVersion < 11) await _migrarV11(db);
    if (oldVersion < 12) await _migrarV12(db);
    if (oldVersion < 13) await _migrarV13(db);
    if (oldVersion < 16) await _migrarV16(db);
    if (oldVersion < 17) await _migrarV17(db);
    if (oldVersion < 18) await _migrarV18(db);
    if (oldVersion < 19) await _migrarV19(db);
    if (oldVersion < 20) await _migrarV20(db);
    if (oldVersion < 22) await _migrarV22(db);
    if (oldVersion < 23) await migrateSensitiveCachesV23(db);
    if (oldVersion < 24) await _migrarV24(db);
    if (oldVersion < 25) await ensureSchemaCompatibility(db);
    await ensureIndexes(db);
  }

  Future<void> _ejecutarAlterSeguro(
    Database db,
    String sql,
    String mensajeDebug,
  ) async {
    try {
      await db.execute(sql);
    } catch (e, st) {
      RegistroApp.debug('$mensajeDebug ($e)', tag: 'LOCAL_DB');
      RegistroApp.warn(
        'Detalle error migración',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _migrarV9(Database db) async {
    const columns = [
      'subtotal',
      'igv',
      'documento_cliente',
      'nombre_cliente',
    ];
    for (final col in columns) {
      await _ejecutarAlterSeguro(
        db,
        'ALTER TABLE ventas_pendientes ADD COLUMN $col TEXT',
        'Columna ya existe en ventas_pendientes: $col',
      );
    }
  }

  Future<void> _migrarV10(Database db) async {
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE ventas_pendientes ADD COLUMN estado TEXT DEFAULT "PENDIENTE"',
      'Columna estado ya existe en ventas_pendientes',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE ventas_pendientes ADD COLUMN error_msg TEXT',
      'Columna error_msg ya existe en ventas_pendientes',
    );
  }

  Future<void> _migrarV11(Database db) async {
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
  }

  Future<void> _migrarV12(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_cache (
        producto_id TEXT PRIMARY KEY,
        cantidad INTEGER NOT NULL DEFAULT 0,
        sincronizado_at TEXT,
        FOREIGN KEY (producto_id) REFERENCES productos_cache(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _migrarV13(Database db) async {
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE productos_cache ADD COLUMN last_sync_timestamp TEXT',
      'Columna last_sync_timestamp ya existe en productos_cache',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE productos_cache ADD COLUMN local_version INTEGER DEFAULT 0',
      'Columna local_version ya existe en productos_cache',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE productos_cache ADD COLUMN sync_hash TEXT',
      'Columna sync_hash ya existe en productos_cache',
    );
  }

  Future<void> _migrarV16(Database db) async {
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
  }

  Future<void> _migrarV17(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        accion TEXT NOT NULL,
        usuario TEXT,
        detalle TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _migrarV18(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS clientes_cache (
        numero TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        direccion TEXT,
        tipo TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _migrarV19(Database db) async {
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
  }

  Future<void> _migrarV20(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS config_correlativos (
        tipo_documento TEXT NOT NULL, -- 01 factura, 03 boleta
        serie TEXT NOT NULL,
        ultimo_numero INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (tipo_documento, serie)
      )
    ''');
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE venta_items ADD COLUMN producto_nombre TEXT',
      'Columna producto_nombre ya existe en venta_items',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE venta_items ADD COLUMN sku TEXT',
      'Columna sku ya existe en venta_items',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE venta_items ADD COLUMN presentacion_id TEXT',
      'Columna presentacion_id ya existe en venta_items',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE venta_items ADD COLUMN presentacion_nombre TEXT',
      'Columna presentacion_nombre ya existe en venta_items',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE ventas_pendientes ADD COLUMN estado_sunat TEXT DEFAULT "PENDIENTE"',
      'Columna estado_sunat ya existe en ventas_pendientes',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE ventas_pendientes ADD COLUMN estado TEXT DEFAULT "PENDIENTE"',
      'Columna estado ya existe en ventas_pendientes',
    );
    await _ejecutarAlterSeguro(
      db,
      'ALTER TABLE ventas_pendientes ADD COLUMN sync_hash TEXT',
      'Columna sync_hash ya existe en ventas_pendientes',
    );
  }

  Future<void> _migrarV22(Database db) async {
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
  }

  Future<void> _migrarV24(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS monitoreo_api (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        metodo TEXT NOT NULL,
        latencia REAL NOT NULL,
        exito INTEGER NOT NULL,
        fecha TEXT NOT NULL
      )
    ''');
  }

  /// Verifica y agrega columnas o tablas faltantes para compatibilidad.
  Future<void> ensureSchemaCompatibility(Database db) =>
      _compatibilidad.ensureSchemaCompatibility(db);

  /// Ejecuta la migración v23 para cifrado e índices ciegos en cachés sensibles.
  Future<void> migrateSensitiveCachesV23(Database db) =>
      _v23Sensible.migrateSensitiveCachesV23(db);

  /// Crea las tablas base de la base de datos local SQLite.
  Future<void> createTables(Database db) => _esquemaBase.createTables(db);

  /// Asegura la existencia de todos los índices de rendimiento.
  Future<void> ensureIndexes(Database db) => _esquemaBase.ensureIndexes(db);

  /// Limpia por completo las tablas operativas locales dentro de una transacción.
  Future<void> hardResetDatabase() async {
    final db = await _obtenerDb();
    await db.transaction((txn) async {
      await txn.delete('productos_cache');
      await txn.delete('presentaciones');
      await txn.delete('ventas_pendientes');
      await txn.delete('venta_items');
      await txn.delete('sync_queue_v2');
      await txn.delete('print_queue');
      await txn.delete('caja_turnos');
      await txn.delete('document_cache');
      await txn.delete('clientes_cache');
      await txn.delete('stock_depositos');
      await txn.delete('paquetes_abiertos');
      await txn.delete('config_correlativos');
    });
    RegistroApp.info('Hard Reset ejecutado: DB local limpia', tag: 'LOCAL_DB');
  }
}
