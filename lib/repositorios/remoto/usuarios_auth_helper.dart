import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Helper para operaciones de autenticación, PIN admin y seguridad de sesión.
class UsuariosAuthHelper {
  UsuariosAuthHelper({
    required SupabaseClient Function() clientProvider,
    required SupabaseClient? Function() maybeClientProvider,
  })  : _clientProvider = clientProvider,
        _maybeClientProvider = maybeClientProvider;

  final SupabaseClient Function() _clientProvider;
  final SupabaseClient? Function() _maybeClientProvider;

  SupabaseClient get _client => _clientProvider();

  Future<bool?> verificarPinAdmin(String pin) async {
    final activeClient = _maybeClientProvider();
    if (activeClient == null || activeClient.auth.currentUser == null) {
      return null;
    }
    final clean = pin.trim();
    if (clean.isEmpty) return false;
    try {
      final res = await activeClient
          .rpc('verificar_pin_admin', params: {'p_pin': clean})
          .timeout(const Duration(seconds: 10));
      return res == true;
    } catch (e, st) {
      RegistroApp.warn(
        'verificar_pin_admin no disponible; se usará fallback local',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  Future<String?> cambiarPassword({required String nuevaPassword}) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: nuevaPassword));
      return null;
    } on AuthException catch (e, st) {
      RegistroApp.warn(
        'Error AuthException actualizando contraseña',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
      return e.message;
    } catch (e, st) {
      RegistroApp.error(
        'Error actualizando contraseña',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
      return 'No se pudo actualizar la contraseña';
    }
  }

  Future<String?> cambiarEmail({required String nuevoEmail}) async {
    try {
      await _client.auth.updateUser(UserAttributes(email: nuevoEmail.trim()));
      return null;
    } on AuthException catch (e, st) {
      RegistroApp.warn(
        'Error AuthException actualizando correo',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
      return e.message;
    } catch (e, st) {
      RegistroApp.error(
        'Error actualizando correo',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
      return 'No se pudo actualizar el correo: $e';
    }
  }

  Future<AuthResponse?> iniciarSesion(String email, String password) async {
    try {
      final rawId = email.trim();
      if (!rawId.contains('@')) {
        final fnRes = await _client.functions.invoke(
          'auth_login_dni',
          body: {'identificador': rawId, 'password': password},
        );
        final data = fnRes.data;
        final refreshToken = data is Map ? data['refresh_token']?.toString() : null;
        if (fnRes.status < 200 ||
            fnRes.status >= 300 ||
            refreshToken == null ||
            refreshToken.isEmpty) {
          final errMsg = data is Map && data['error'] != null
              ? data['error'].toString().trim()
              : 'Credenciales inválidas';
          throw AuthException(
            errMsg.isNotEmpty ? errMsg : 'Credenciales inválidas',
          );
        }
        final sessionRes = await _client.auth.setSession(refreshToken);
        RegistroApp.info('Login DNI OK: ${sessionRes.user?.email}', tag: 'AUTH');
        return sessionRes;
      }
      final response = await _client.auth
          .signInWithPassword(email: rawId, password: password);
      RegistroApp.info('Login OK: ${response.user?.email}', tag: 'AUTH');
      return response;
    } on FunctionException catch (e, st) {
      final details = e.details;
      final msg = (details is Map && details['error'] != null)
          ? details['error'].toString().trim()
          : (details is String && details.trim().isNotEmpty)
              ? details.trim()
              : 'Credenciales inválidas';
      RegistroApp.error(
        'Error FunctionException (${e.status}): $msg',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
      throw AuthException(msg.isNotEmpty ? msg : 'Credenciales inválidas');
    } on AuthException catch (e, st) {
      RegistroApp.error(
        'Error AuthException: ${e.message}',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
      rethrow;
    } catch (e, st) {
      RegistroApp.error(
        'Error inesperado en login',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  Future<void> actualizarPasswordObligatoria(String nuevaPassword) async {
    await _client.auth.updateUser(
      UserAttributes(
        password: nuevaPassword,
        data: const {'requiere_cambio_password': false},
      ),
    );
    await _client.rpc('marcar_password_cambiada');
  }

  Future<bool> desbloquearIpLogin(String ip) async {
    final res = await _client.rpc(
      'desbloquear_ip_login',
      params: {'p_ip': ip.trim()},
    );
    return res == true;
  }
}
