import 'package:sqflite/sqflite.dart';
import 'db_local_conexion.dart';

/// Repositorio local para configuración de empresa y correlativos fiscales.
class RepositorioConfigLocal {
  final ProveedorDbLocal _obtenerDb;

  /// Crea el repositorio recibiendo el proveedor de base de datos local.
  const RepositorioConfigLocal(this._obtenerDb);

  /// Obtiene la configuración de empresa almacenada localmente, si existe.
  Future<Map<String, dynamic>?> getEmpresaConfig() async {
    final db = await _obtenerDb();
    final rows = await db.query('empresa_config', limit: 1);
    if (rows.isEmpty) return null;
    return rows.first;
  }

  /// Inserta o reemplaza la configuración de empresa en `empresa_config`.
  Future<void> upsertEmpresaConfig(Map<String, dynamic> values) async {
    final db = await _obtenerDb();
    await db.insert(
      'empresa_config',
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Establece manualmente la serie y último número de un tipo de documento.
  Future<void> setCorrelativoManual({
    required String tipoDoc,
    required String serie,
    required int ultimoNumero,
  }) async {
    final db = await _obtenerDb();
    await db.transaction((txn) async {
      await txn.delete(
        'config_correlativos',
        where: 'tipo_documento = ?',
        whereArgs: [tipoDoc],
      );
      await txn.insert('config_correlativos', {
        'tipo_documento': tipoDoc,
        'serie': serie,
        'ultimo_numero': ultimoNumero,
      });
    });
  }

  /// Consulta la configuración de correlativo para [tipoDoc].
  Future<Map<String, dynamic>?> obtenerCorrelativoConfig({
    required String tipoDoc,
  }) async {
    final db = await _obtenerDb();
    final rows = await db.query(
      'config_correlativos',
      where: 'tipo_documento = ?',
      whereArgs: [tipoDoc],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Lista todas las configuraciones locales de correlativos.
  Future<List<Map<String, dynamic>>> getAllCorrelativos() async {
    final db = await _obtenerDb();
    return db.query('config_correlativos');
  }

  /// Reemplaza en una transacción los correlativos locales con los de Supabase.
  Future<void> syncCorrelativosDesdeSupabase(
    List<Map<String, dynamic>> rows,
  ) async {
    final db = await _obtenerDb();
    await db.transaction((txn) async {
      await txn.delete('config_correlativos');
      for (final r in rows) {
        final tipo = r['tipo_documento']?.toString();
        await txn.insert('config_correlativos', {
          'tipo_documento': tipo == 'NV' ? '00' : tipo,
          'serie': r['serie'],
          'ultimo_numero': r['ultimo_numero'],
        });
      }
    });
  }

  /// Atajo estático compatible con llamadores existentes.
  static Future<Map<String, dynamic>?> getCorrelativoConfig({
    required String tipoDoc,
  }) {
    return const RepositorioConfigLocal(DbLocalConexion.obtenerDatabase)
        .obtenerCorrelativoConfig(tipoDoc: tipoDoc);
  }
}
