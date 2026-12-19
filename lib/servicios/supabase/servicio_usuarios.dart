import 'package:supabase_flutter/supabase_flutter.dart';
import '../../utilidades/registro_app.dart';

class ServicioUsuariosSupabase {
  static SupabaseClient get _client => Supabase.instance.client;
  static const Set<String> _rolesPermitidos = {'ADMIN', 'ALMACEN', 'VENTAS'};

  static String _limpiarTexto(String value) => value.trim();

  static void _validarInvitacion({
    required String email,
    required String nombre,
    required String apellido,
    required String rol,
  }) {
    final emailOk = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    if (!emailOk) {
      throw ArgumentError('Email inválido');
    }
    if (nombre.isEmpty) {
      throw ArgumentError('Nombre es obligatorio');
    }
    if (apellido.isEmpty) {
      throw ArgumentError('Apellido es obligatorio');
    }
    if (!_rolesPermitidos.contains(rol)) {
      throw ArgumentError('Rol inválido: $rol');
    }
  }

  /// Stream de perfiles (usuarios) en tiempo real.
  static Stream<List<Map<String, dynamic>>> streamUsuarios({int limit = 100}) {
    return _client
        .from('perfiles')
        .stream(primaryKey: ['id'])
        .order('nombre', ascending: true)
        .limit(limit);
  }

  /// Actualiza un campo del perfil sincronizando `auth.users` y `audit_logs`.
  static Future<void> actualizarCampoPerfil(
    String id,
    String campo,
    dynamic valor,
  ) =>
      actualizarUsuarioCompleto(id, {campo: valor});

  /// Activa o desactiva un usuario (`ACTIVO` / `INACTIVO`) de forma segura.
  static Future<void> actualizarEstado(String id, String estado) =>
      actualizarUsuarioCompleto(id, {'estado': estado.toUpperCase()});

  /// Consulta datos de persona por DNI usando la Edge Function `consultar-documento`.
  static Future<Map<String, dynamic>?> consultarDni(String dni) async {
    try {
      final res = await _client.functions.invoke(
        'consultar-documento',
        body: {'numero': dni.trim()},
      );
      if (res.status >= 200 && res.status < 300 && res.data is Map) {
        return Map<String, dynamic>.from(res.data as Map);
      }
      return null;
    } catch (e) {
      RegistroApp.warn('Error consultando DNI en admin', tag: 'USUARIOS', error: e);
      return null;
    }
  }

  /// Crea usuario vía función segura en backend (`admin_invitar_usuario`).
  static Future<void> invitarUsuario({
    required String email,
    required String nombre,
    required String apellido,
    required String rol,
    String? dni,
    String? alias,
    String? password,
    bool puedeAnular = false,
  }) async {
    try {
      final emailLimpio = _limpiarTexto(email).toLowerCase();
      final nombreLimpio = _limpiarTexto(nombre);
      final apellidoLimpio = _limpiarTexto(apellido);
      final rolLimpio = _limpiarTexto(rol).toUpperCase();
      final dniLimpio = _limpiarTexto(dni ?? '');
      final aliasLimpio = _limpiarTexto(alias ?? '').toUpperCase();
      final passLimpio = _limpiarTexto(password ?? '');

      _validarInvitacion(
        email: emailLimpio,
        nombre: nombreLimpio,
        apellido: apellidoLimpio,
        rol: rolLimpio,
      );

      final response =
          await _client.functions.invoke('admin_invitar_usuario', body: {
        'accion': 'CREATE',
        'email': emailLimpio,
        'nombre': nombreLimpio,
        'apellido': apellidoLimpio,
        'rol': rolLimpio,
        'puede_anular': puedeAnular,
        if (dniLimpio.isNotEmpty) 'dni': dniLimpio,
        if (aliasLimpio.isNotEmpty) 'alias': aliasLimpio,
        if (passLimpio.isNotEmpty) 'password': passLimpio,
      });

      if (response.status < 200 || response.status >= 300) {
        final data = response.data;
        final details = data == null ? '' : ': $data';
        throw Exception('Error creando usuario (HTTP ${response.status})$details');
      }
    } catch (e) {
      RegistroApp.error('Error creando usuario', tag: 'USUARIOS', error: e);
      rethrow;
    }
  }

  /// Elimina un usuario de Supabase Auth y perfiles (solo Admin).
  static Future<void> eliminarUsuario(String userId) async {
    final response =
        await _client.functions.invoke('admin_invitar_usuario', body: {
      'accion': 'DELETE',
      'user_id': userId,
    });
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Error eliminando usuario: ${response.data}');
    }
  }

  /// Restablece la contraseña de un usuario desde Admin.
  static Future<void> restablecerPassword(
    String userId,
    String nuevaPassword, {
    bool forzarCambio = true,
  }) async {
    final response =
        await _client.functions.invoke('admin_invitar_usuario', body: {
      'accion': 'RESET_PASSWORD',
      'user_id': userId,
      'password': nuevaPassword.trim(),
      'requiere_cambio_password': forzarCambio,
    });
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Error actualizando contraseña: ${response.data}');
    }
  }

  /// Actualiza datos completos de un usuario en `auth.users` y `perfiles`.
  static Future<void> actualizarUsuarioCompleto(
    String userId,
    Map<String, dynamic> data,
  ) async {
    try {
      final response =
          await _client.functions.invoke('admin_invitar_usuario', body: {
        'accion': 'UPDATE',
        'user_id': userId,
        ...data,
      });
      if (response.status < 200 || response.status >= 300) {
        throw Exception('Error actualizando usuario: ${response.data}');
      }
    } catch (e) {
      RegistroApp.error(
        'Error actualizando usuario completo',
        tag: 'USUARIOS',
        error: e,
      );
      rethrow;
    }
  }

  /// Compatibilidad con llamadas previas de edición de perfil.
  static Future<void> actualizarDatosPerfil(
    String id,
    Map<String, dynamic> data,
  ) =>
      actualizarUsuarioCompleto(id, data);
}
