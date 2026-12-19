import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servicio_db_local.dart';
import '../servicio_sesion.dart';
import '../../utilidades/registro_app.dart';

/// Servicio centralizado de auditoría y logs en la nube (`public.audit_logs`)
/// con respaldo local en SQLite cuando no hay conectividad.
class ServicioAuditoriaSupabase {
  static SupabaseClient get _client => Supabase.instance.client;

  static String get _origenActual {
    if (kIsWeb) return 'BiPenc Web';
    if (Platform.isAndroid) return 'BiPenc Android';
    if (Platform.isIOS) return 'BiPenc iOS';
    if (Platform.isLinux) return 'BiPenc Linux';
    return 'BiPenc';
  }

  /// Registra una acción del usuario en Supabase (`registrar_log_app`) y en SQLite local.
  static Future<void> registrarEvento({
    required String modulo,
    required String operacion,
    String tabla = 'app',
    String registroId = '',
    Map<String, dynamic>? detalle,
  }) async {
    final usuario = ServicioSesion().perfil?.nombreCompleto ?? 'Sistema';
    final payloadDetalle = detalle ?? <String, dynamic>{};

    try {
      await RepositorioAuditoriaLocal.logAudit(
        accion: '${modulo.toUpperCase()}:${operacion.toUpperCase()}',
        usuario: usuario,
        detalle: jsonEncode({
          'origen': _origenActual,
          'tabla': tabla,
          'registro_id': registroId,
          ...payloadDetalle,
        }),
      );
    } catch (e) {
      RegistroApp.warn('No se pudo guardar log local', tag: 'AUDIT', error: e);
    }

    if (_client.auth.currentUser == null) return;

    try {
      await _client.rpc('registrar_log_app', params: {
        'p_modulo': modulo.toUpperCase(),
        'p_operacion': operacion.toUpperCase(),
        'p_tabla': tabla,
        'p_registro_id': registroId,
        'p_origen': _origenActual,
        'p_detalle': payloadDetalle,
      });
    } catch (e) {
      RegistroApp.warn('Fallo al enviar log a Supabase', tag: 'AUDIT', error: e);
    }
  }

  /// Consulta los logs centralizados en Supabase (solo administradores).
  static Future<List<Map<String, dynamic>>> obtenerLogs({
    String? modulo,
    int limit = 120,
  }) async {
    try {
      var query = _client.from('audit_logs').select(
            'id, tabla, operacion, registro_id, usuario_nombre, rol, origen, modulo, detalle, created_at',
          );

      if (modulo != null && modulo.isNotEmpty && modulo != 'TODOS') {
        query = query.eq('modulo', modulo);
      }

      final rows = await query
          .order('created_at', ascending: false)
          .limit(limit.clamp(1, 500));

      return List<Map<String, dynamic>>.from(rows);
    } catch (e) {
      RegistroApp.error('Error consultando audit_logs en Supabase',
          tag: 'AUDIT', error: e);
      rethrow;
    }
  }

  /// Ejecuta la purga manual de registros con más de [dias] días de antigüedad.
  static Future<Map<String, dynamic>> purgarLogsAntiguos({int dias = 90}) async {
    try {
      final res = await _client.rpc('purgar_logs_antiguos', params: {
        'p_dias_retencion': dias,
      });
      if (res is Map<String, dynamic>) return res;
      return {'resultado': res.toString()};
    } catch (e) {
      RegistroApp.error('Error purgando logs antiguos', tag: 'AUDIT', error: e);
      rethrow;
    }
  }
}
