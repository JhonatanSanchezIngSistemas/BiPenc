import 'db_local_conexion.dart';

/// Repositorio local para registros de auditoría operativa en SQLite.
class RepositorioAuditoriaLocal {
  final ProveedorDbLocal _obtenerDb;

  /// Crea el repositorio recibiendo el proveedor de base de datos local.
  const RepositorioAuditoriaLocal(this._obtenerDb);

  /// Registra un evento de auditoría en la tabla `audit_logs`.
  Future<void> guardarAudit({
    required String accion,
    String? usuario,
    String? detalle,
  }) async {
    final db = await _obtenerDb();
    await db.insert('audit_logs', {
      'accion': accion,
      'usuario': usuario,
      'detalle': detalle,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Obtiene los últimos registros de auditoría ordenados del más reciente al más antiguo.
  Future<List<Map<String, dynamic>>> obtenerAuditLogs({int limit = 50}) async {
    final db = await _obtenerDb();
    return db.query('audit_logs', orderBy: 'created_at DESC', limit: limit);
  }

  /// Atajo estático compatible con llamadores existentes.
  static Future<void> logAudit({
    required String accion,
    String? usuario,
    String? detalle,
  }) {
    return const RepositorioAuditoriaLocal(DbLocalConexion.obtenerDatabase)
        .guardarAudit(accion: accion, usuario: usuario, detalle: detalle);
  }
}
