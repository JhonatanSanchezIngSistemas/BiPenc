import '../../utilidades/registro_app.dart';
import '../servicio_cifrado.dart';
import 'cifrado_db_local.dart';
import 'db_local_conexion.dart';

/// Repositorio local de consultas, descifrado PII y mantenimiento de ventas.
class RepositorioVentasConsulta {
  final ProveedorDbLocal _obtenerDb;
  final CifradoDbLocal _cifrado;

  /// Crea el repositorio de consultas de ventas con dependencias inyectadas.
  const RepositorioVentasConsulta(
    this._obtenerDb, {
    CifradoDbLocal cifrado = const CifradoDbLocal(),
  }) : _cifrado = cifrado;

  /// Obtiene los ítems asociados a [ventaId] ordenados por inserción.
  Future<List<Map<String, dynamic>>> obtenerItemsDeVenta(int ventaId) async {
    final db = await _obtenerDb();
    return db.query(
      'venta_items',
      where: 'venta_id = ?',
      whereArgs: [ventaId],
      orderBy: 'id ASC',
    );
  }

  /// Purga ventas sincronizadas y cola legacy con más de 30 días.
  Future<int> purgarDatosAntiguos() async {
    final db = await _obtenerDb();
    final limitDate =
        DateTime.now().subtract(const Duration(days: 30)).toIso8601String();

    final count = await db.delete(
      'ventas_pendientes',
      where: 'creado_at < ? AND sincronizado = 1',
      whereArgs: [limitDate],
    );

    await db.delete(
      'sync_queue',
      where: 'creado_at < ?',
      whereArgs: [limitDate],
    );

    RegistroApp.info(
      'Mantenimiento: Purga de $count ventas antiguas completada',
      tag: 'LOCAL_DB',
    );
    return count;
  }

  /// Reserva atómicamente las ventas pendientes como `SINCRONIZANDO` y las descifra.
  Future<List<Map<String, dynamic>>> obtenerVentasPendientes() async {
    final db = await _obtenerDb();
    final rows = await db.transaction((txn) async {
      await txn.update(
        'ventas_pendientes',
        {'estado': 'PENDIENTE'},
        where: 'sincronizado = 0 AND estado = ?',
        whereArgs: ['SINCRONIZANDO'],
      );

      await txn.update(
        'ventas_pendientes',
        {'estado': 'SINCRONIZANDO'},
        where: 'sincronizado = 0 AND (estado IS NULL OR estado != ?)',
        whereArgs: ['SINCRONIZANDO'],
      );
      return await txn.query(
        'ventas_pendientes',
        where: 'estado = ? AND (anulado IS NULL OR anulado = 0)',
        whereArgs: ['SINCRONIZANDO'],
        orderBy: 'creado_at ASC',
      );
    });

    return rows.map((r) => _descifrarPiiVenta(r)).toList();
  }

  /// Lista las últimas ventas registradas y descifra sus datos de cliente.
  Future<List<Map<String, dynamic>>> getUltimasVentas({
    int limit = 100,
    bool includeAnuladas = false,
  }) async {
    final db = await _obtenerDb();
    final rows = await db.query(
      'ventas_pendientes',
      where: includeAnuladas ? null : '(anulado IS NULL OR anulado = 0)',
      orderBy: 'creado_at DESC',
      limit: limit,
    );
    return rows.map((r) => _descifrarPiiVenta(r)).toList();
  }

  /// Busca ventas por correlativo o ID numérico y descifra sus campos PII.
  Future<List<Map<String, dynamic>>> buscarVentasPorCorrelativo(
    String query, {
    int limit = 100,
    bool includeAnuladas = true,
  }) async {
    final db = await _obtenerDb();
    final q = query.trim();
    late final List<Map<String, Object?>> rows;
    final anuladoClause =
        includeAnuladas ? '' : ' AND (anulado IS NULL OR anulado = 0)';
    if (q.isEmpty) {
      rows = await db.query(
        'ventas_pendientes',
        where: includeAnuladas ? null : '(anulado IS NULL OR anulado = 0)',
        orderBy: 'creado_at DESC',
        limit: limit,
      );
    } else {
      rows = await db.query(
        'ventas_pendientes',
        where: '(correlativo LIKE ? OR CAST(id AS TEXT) LIKE ?)$anuladoClause',
        whereArgs: ['%$q%', '%$q%'],
        orderBy: 'creado_at DESC',
        limit: limit,
      );
    }
    return rows
        .map((r) => _descifrarPiiVenta(Map<String, dynamic>.from(r)))
        .toList();
  }

  Map<String, dynamic> _descifrarPiiVenta(Map<String, dynamic> row) {
    final mutableRow = Map<String, dynamic>.from(row);
    final enc = _cifrado.obtenerCifradorInicializado();
    if (enc == null) return mutableRow;

    _descifrarCampoVenta(mutableRow, 'documento_cliente', enc, 'documento cliente');
    _descifrarCampoVenta(mutableRow, 'nombre_cliente', enc, 'nombre cliente');
    return mutableRow;
  }

  void _descifrarCampoVenta(
    Map<String, dynamic> row,
    String campo,
    ServicioCifrado enc,
    String etiqueta,
  ) {
    final valor = row[campo] as String?;
    if (valor == null || valor.isEmpty) return;
    try {
      if (valor.startsWith(CifradoDbLocal.encPrefix)) {
        row[campo] = _cifrado.descifrarCampo(enc, valor);
      } else {
        row[campo] = enc.desencriptar(valor);
      }
    } catch (e, st) {
      RegistroApp.debug('No se pudo descifrar $etiqueta ($e)', tag: 'LOCAL_DB');
      RegistroApp.warn(
        'Detalle descifrado',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
    }
  }
}
