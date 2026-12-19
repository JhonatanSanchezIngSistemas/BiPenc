import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../servicios/servicio_supabase.dart';
import '../../../utilidades/registro_app.dart';
import '../dominio/modelos_asistente_ia.dart';

/// Repositorio encargado de comunicarse con la Edge Function `asistente-ia`
/// y la tabla puente `public.solicitudes_ia`.
class RepositorioAsistenteIa {
  RepositorioAsistenteIa({SupabaseClient? client})
    : _clientOverride = client;

  final SupabaseClient? _clientOverride;

  SupabaseClient get _client => _clientOverride ?? ServicioSupabase.client;

  /// Envía una consulta de lenguaje natural al asistente IA con fallback de APIs.
  Future<RespuestaAsistenteIa> consultar(String mensaje) async {
    final limpio = mensaje.trim();
    if (limpio.isEmpty || limpio.length > 500) {
      throw const ExcepcionAsistenteIa(
        'Escribe una consulta entre 1 y 500 caracteres.',
      );
    }

    try {
      final res = await _client.functions.invoke(
        'asistente-ia',
        body: {'mensaje': limpio},
      );
      final data = res.data;
      if (res.status >= 400 || data is! Map) {
        final msg = data is Map ? (data['error'] ?? '').toString() : '';
        throw ExcepcionAsistenteIa(
          msg.isNotEmpty ? msg : 'No se pudo obtener respuesta del asistente.',
          codigo: res.status,
        );
      }
      return RespuestaAsistenteIa.fromJson(Map<String, dynamic>.from(data));
    } on FunctionException catch (e, st) {
      RegistroApp.error(
        'Error invocando Edge Function asistente-ia',
        tag: 'IA',
        error: e,
        stackTrace: st,
      );
      final detail = e.details is Map ? (e.details['error'] ?? '') : '';
      throw ExcepcionAsistenteIa(
        detail.toString().isNotEmpty
            ? detail.toString()
            : 'Error temporal del asistente IA.',
        codigo: e.status,
      );
    }
  }

  /// Registra una solicitud `pendiente` para revisión y aprobación del Admin.
  Future<void> enviarSolicitud({
    required String mensajeUsuario,
    required PropuestaCambioIa propuesta,
    required String usuarioNombre,
    ProductoIa? productoActual,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const ExcepcionAsistenteIa('Sesión requerida para enviar solicitudes.');
    }

    await _client.from('solicitudes_ia').insert({
      'usuario_id': userId,
      'usuario_nombre': usuarioNombre,
      'mensaje_usuario': mensajeUsuario.trim().substring(
        0,
        mensajeUsuario.trim().length > 500 ? 500 : mensajeUsuario.trim().length,
      ),
      'producto_id': propuesta.productoId,
      'accion': propuesta.accion,
      'datos_actuales': productoActual?.toSnapshotJson() ?? <String, dynamic>{},
      'datos_propuestos': propuesta.datosPropuestos,
      'motivo': propuesta.motivo,
      'estado': 'pendiente',
    });
  }

  /// Lista solicitudes pendientes de aprobación (uso exclusivo ADMIN).
  Future<List<SolicitudIa>> listarPendientes({int limite = 30}) async {
    final rows = await _client
        .from('solicitudes_ia')
        .select(
          'id, usuario_nombre, mensaje_usuario, producto_id, accion, '
          'datos_actuales, datos_propuestos, motivo, estado, created_at',
        )
        .eq('estado', 'pendiente')
        .order('created_at', ascending: false)
        .limit(limite);

    return (rows as List)
        .whereType<Map>()
        .map((m) => SolicitudIa.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  /// Aprueba o rechaza una solicitud mediante la RPC atómica solo para ADMIN.
  Future<void> resolverSolicitud({
    required String solicitudId,
    required bool aprobar,
    String? motivoRechazo,
  }) async {
    await _client.rpc(
      'resolver_solicitud_ia',
      params: {
        'p_solicitud_id': solicitudId,
        'p_aprobar': aprobar,
        'p_motivo_rechazo': motivoRechazo,
      },
    );
  }
}
