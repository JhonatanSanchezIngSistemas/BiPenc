import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_cifrado.dart';
import 'package:bipenc/servicios/servicio_seguridad.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Constitución BiPenc — Artículo 1:
/// Gestión del bloqueo de sesión por inactividad de 15 minutos.
/// La huella solo se pide al (a) abrir la app en frío o (b) tras 15 min sin uso.
class GestorSesion extends ChangeNotifier {
  static const _kLastActivityKey = 'last_activity_ts';
  static const _inactivityMinutes = 15;

  final LocalAuthentication _auth = LocalAuthentication();
  Timer? _inactivityTimer;
  bool _bloqueado = false;
  bool _biometricoDisponible = false;

  bool get bloqueado => _bloqueado;
  bool get biometricoDisponible => _biometricoDisponible;

  GestorSesion() {
    _init();
  }

  Future<void> _init() async {
    // Inicializar encriptación para proteger datos de sesión
    try {
      await ServicioCifrado().init();
    } catch (e, st) {
      debugPrint('[GestorSesion] ⚠️ Encryption init fallback: $e');
      RegistroApp.warn(
        'Encryption init fallback en GestorSesion',
        tag: 'SESSION',
        error: e,
        stackTrace: st,
      );
    }
    _biometricoDisponible = _biometriaSoportada();
    if (_biometricoDisponible) {
      try {
        _biometricoDisponible = await _auth.canCheckBiometrics;
      } catch (e, st) {
        // En plataformas no soportadas por el plugin (como Desktop Linux sin setup)
        // se atrapa MissingPluginException silenciosamente.
        debugPrint('[GestorSesion] Biometría no disponible (catch): $e');
        RegistroApp.warn(
          'Biometría no disponible al inicializar GestorSesion',
          tag: 'SESSION',
          error: e,
          stackTrace: st,
        );
        _biometricoDisponible = false;
      }
    }
    await _checkInactivity();
    registrarActividad();
  }

  /// Registra actividad del usuario → reinicia el timer de 60 minutos.
  void registrarActividad() {
    _inactivityTimer?.cancel();
    _guardarTimestamp();
    _inactivityTimer = Timer(
      const Duration(minutes: _inactivityMinutes),
      _bloquearPorInactividad,
    );
  }

  Future<void> _guardarTimestamp() async {
    final prefs = await SharedPreferences.getInstance();
    final ts = DateTime.now().millisecondsSinceEpoch.toString();
    try {
      if (ServicioCifrado().isInitialized) {
        final encrypted = ServicioCifrado().encriptar(ts);
        await prefs.setString(_kLastActivityKey, encrypted);
      } else {
        await prefs.setString(_kLastActivityKey, ts);
      }
    } catch (e, st) {
      // Fallback sin encriptar si hay error
      RegistroApp.warn(
        'Error cifrando timestamp de actividad; usando fallback plano',
        tag: 'SESSION',
        error: e,
        stackTrace: st,
      );
      await prefs.setString(_kLastActivityKey, ts);
    }
  }

  /// Verifica si ya pasaron 15 min desde el último uso (aplica a todos los roles).
  Future<void> _checkInactivity() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kLastActivityKey);
    if (raw == null) {
      _bloqueado = false;
      await _guardarTimestamp();
      notifyListeners();
      return;
    }
    try {
      if (ServicioCifrado().isInitialized && !raw.contains('.')) {
        _bloqueado = true;
        notifyListeners();
        return;
      }
      final lastTs = ServicioCifrado().isInitialized && raw.contains('.')
          ? int.parse(ServicioCifrado().desencriptar(raw))
          : int.parse(raw);
      final elapsed = DateTime.now().millisecondsSinceEpoch - lastTs;
      if (elapsed >= _inactivityMinutes * 60 * 1000) {
        _bloqueado = true;
        notifyListeners();
      }
    } catch (e, st) {
      debugPrint('[GestorSesion] Error decrypting timestamp: $e');
      RegistroApp.error(
        'Error desencriptando timestamp de actividad',
        tag: 'SESSION',
        error: e,
        stackTrace: st,
      );
      _bloqueado = true;
      notifyListeners();
    }
  }

  void _bloquearPorInactividad() {
    _bloqueado = true;
    notifyListeners();
    debugPrint('[GestorSesion] Bloqueado por inactividad de ${_inactivityMinutes}min');
  }

  /// Intenta desbloquear con huella digital (Solo si usuario presiona botón).
  /// No se llama automáticamente. GuardiaSesion maneja el UI.
  /// Esta es una operación A DEMANDA, no automática.
  Future<bool> desbloquear() async {
    if (!_biometriaSoportada() || !_biometricoDisponible) {
      debugPrint('[GestorSesion] Biometría no disponible, se requiere PIN/Clave');
      return false;
    }
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Identifícate para continuar en BiPenc',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (ok) {
        _bloqueado = false;
        registrarActividad();
        notifyListeners();
        debugPrint('[GestorSesion] Desbloqueado correctamente');
      }
      return ok;
    } catch (e, st) {
      // Error técnico biométrico: mantener bloqueado por seguridad.
      debugPrint('[GestorSesion] Error biométrico: $e');
      RegistroApp.warn(
        'Error técnico biométrico al desbloquear sesión',
        tag: 'SESSION',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  /// Desbloquea la sesión validando PIN administrativo remoto/local o PIN BCrypt de usuario.
  Future<bool> desbloquearConPin(String pin) async {
    final clean = pin.trim();
    if (clean.isEmpty) return false;
    final sesion = ServicioSesion();
    final perfil = sesion.perfil;
    final esAdmin = perfil == null || sesion.rol == RolesApp.admin;
    final ok = esAdmin
        ? await _desbloquearAdminConPin(clean)
        : await _desbloquearUsuarioConPin(perfil.id, clean);
    if (ok) _completarDesbloqueo();
    return ok;
  }

  Future<bool> _desbloquearAdminConPin(String pin) async {
    final remoto = await ServicioBackend.verificarPinAdmin(pin);
    if (remoto == true) {
      await ServicioSeguridad().cambiarClaveAdministrador(pin);
      return true;
    }
    if (remoto == false || ServicioSeguridad().requiereConfiguracionInicial) {
      return false;
    }
    return ServicioCifrado().validarClaveAdminInterna(pin);
  }

  Future<bool> _desbloquearUsuarioConPin(String userId, String pin) async {
    final seguridad = ServicioSeguridad();
    final tienePin = await seguridad.tienePinUsuarioLocal(userId);
    if (!tienePin) {
      if (pin.length < 6) return false;
      return seguridad.guardarPinUsuarioLocal(userId, pin);
    }
    return seguridad.validarPinUsuarioLocal(userId, pin);
  }

  void _completarDesbloqueo() {
    _bloqueado = false;
    registrarActividad();
    notifyListeners();
    RegistroApp.info('Sesión desbloqueada con PIN', tag: 'SESSION');
  }

  bool _biometriaSoportada() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    super.dispose();
  }

  /// Cierra la sesión manualmente (Logout)
  Future<void> cerrarSesion() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kLastActivityKey);
    _bloqueado = true;
    _inactivityTimer?.cancel();
    notifyListeners();
  }

  /// Marca la sesión como ya autenticada (ej. login biométrico exitoso en LoginPage)
  /// para evitar doble prompt al entrar a rutas protegidas por GuardiaSesion.
  void marcarSesionAutenticada() {
    _bloqueado = false;
    registrarActividad();
    notifyListeners();
  }
}
