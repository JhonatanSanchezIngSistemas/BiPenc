import '../../utilidades/registro_app.dart';
import 'db_local_conexion.dart';

/// Repositorio local para métricas de latencia y disponibilidad de APIs.
class RepositorioMonitoreoLocal {
  final ProveedorDbLocal _obtenerDb;

  /// Crea el repositorio recibiendo el proveedor de base de datos local.
  const RepositorioMonitoreoLocal(this._obtenerDb);

  /// Persiste una métrica de llamada API sin propagar errores de almacenamiento.
  Future<void> registrarMetricaAPI({
    required String metodo,
    required double latencia,
    required bool exito,
  }) async {
    try {
      final db = await _obtenerDb();
      await db.insert('monitoreo_api', {
        'metodo': metodo,
        'latencia': latencia,
        'exito': exito ? 1 : 0,
        'fecha': DateTime.now().toIso8601String(),
      });
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo guardar la métrica de monitoreo',
        tag: 'MONITOREO_API',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Devuelve las métricas más recientes almacenadas en `monitoreo_api`.
  Future<List<Map<String, dynamic>>> obtenerMetricas({int limit = 100}) async {
    final db = await _obtenerDb();
    return await db.query(
      'monitoreo_api',
      orderBy: 'id DESC',
      limit: limit,
    );
  }
}
