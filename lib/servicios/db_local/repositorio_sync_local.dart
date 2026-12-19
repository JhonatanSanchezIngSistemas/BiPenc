import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'db_local_conexion.dart';

/// Repositorio local para las colas de sincronización `sync_queue` y `sync_queue_v2`.
class RepositorioSyncLocal {
  final ProveedorDbLocal _obtenerDb;

  /// Crea el repositorio recibiendo el proveedor de base de datos local.
  const RepositorioSyncLocal(this._obtenerDb);

  /// Cuenta los registros pendientes por sincronizar en `sync_queue_v2`.
  Future<int> countPendingSync() async {
    final db = await _obtenerDb();
    final res = await db.rawQuery(
      'SELECT COUNT(*) as c FROM sync_queue_v2 WHERE sincronizado = 0',
    );
    return (res.first['c'] as int?) ?? 0;
  }

  /// Devuelve los registros de la cola legacy `sync_queue` en orden ascendente.
  Future<List<Map<String, dynamic>>> obtenerSyncQueue() async {
    final db = await _obtenerDb();
    return db.query('sync_queue', orderBy: 'creado_at ASC');
  }

  /// Elimina un registro puntual de la cola legacy `sync_queue`.
  Future<void> eliminarDeSyncQueue(int id) async {
    final db = await _obtenerDb();
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  /// Inserta o reemplaza una operación en la cola `sync_queue_v2`.
  Future<void> insertarEnSyncQueueV2({
    required String id,
    required String tabla,
    required String operacion,
    required String datosJson,
  }) async {
    final db = await _obtenerDb();
    await db.insert(
      'sync_queue_v2',
      {
        'id': id,
        'tabla': tabla,
        'operacion': operacion,
        'datos': datosJson,
        'created_at': DateTime.now().toIso8601String(),
        'intentos': 0,
        'sincronizado': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Encola una operación `UPSERT` de `document_cache` en `sync_queue_v2`.
  Future<void> enqueueDocumentoCache(Map<String, dynamic> payload) async {
    final id =
        'doc_${payload['numero']}_${DateTime.now().millisecondsSinceEpoch}';
    await insertarEnSyncQueueV2(
      id: id,
      tabla: 'document_cache',
      operacion: 'UPSERT',
      datosJson: jsonEncode(payload),
    );
  }

  /// Obtiene hasta 20 operaciones pendientes de `sync_queue_v2` con `<= 5` intentos.
  Future<List<Map<String, dynamic>>> obtenerSyncQueueV2Pendiente() async {
    final db = await _obtenerDb();
    return db.query(
      'sync_queue_v2',
      where: 'sincronizado = 0 AND intentos <= 5',
      orderBy: 'created_at ASC',
      limit: 20,
    );
  }

  /// Marca como sincronizada una operación de `sync_queue_v2`.
  Future<void> marcarSyncQueueV2Sincronizado(String id) async {
    final db = await _obtenerDb();
    await db.update(
      'sync_queue_v2',
      {'sincronizado': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Incrementa el contador de intentos y registra el error de sincronización.
  Future<void> registrarIntentoSyncQueueV2(String id, String? error) async {
    final db = await _obtenerDb();
    await db.rawUpdate(
      '''
      UPDATE sync_queue_v2 
      SET intentos = intentos + 1,
          ultimo_intento = ?,
          error_mensaje = ?
      WHERE id = ?
      ''',
      [DateTime.now().toIso8601String(), error, id],
    );
  }

  /// Indica si existe algún registro pendiente en error o vencido según [threshold].
  Future<bool> existeSyncQueueV2EnAlerta({
    Duration threshold = const Duration(hours: 12),
  }) async {
    final db = await _obtenerDb();
    final cutoff = DateTime.now().subtract(threshold).toIso8601String();
    final rows = await db.rawQuery(
      '''
      SELECT 1
      FROM sync_queue_v2
      WHERE sincronizado = 0
        AND (
          (error_mensaje IS NOT NULL AND error_mensaje != '')
          OR COALESCE(ultimo_intento, created_at) < ?
        )
      LIMIT 1
      ''',
      [cutoff],
    );
    return rows.isNotEmpty;
  }

  /// Purga registros sincronizados de `sync_queue_v2` con más de 7 días.
  Future<void> limpiarSyncQueueV2Antigua() async {
    final db = await _obtenerDb();
    final limit =
        DateTime.now().subtract(const Duration(days: 7)).toIso8601String();
    await db.delete(
      'sync_queue_v2',
      where: 'sincronizado = 1 AND created_at < ?',
      whereArgs: [limit],
    );
  }
}
