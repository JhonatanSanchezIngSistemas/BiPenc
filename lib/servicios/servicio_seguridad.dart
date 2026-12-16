import 'package:bcrypt/bcrypt.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'servicio_cifrado.dart';

/// Servicio centralizado de seguridad — acceso administrativo y PINes.
///
/// Singleton para garantizar consistencia del estado `_needsInitialSetup`
/// entre todos los consumidores de la aplicación.
class ServicioSeguridad {
  // ── Singleton ──
  static final ServicioSeguridad _instance = ServicioSeguridad._();
  factory ServicioSeguridad() => _instance;
  ServicioSeguridad._();

  static const String _adminKey = 'admin_password_hash';
  static const String _setupFlag = 'admin_setup_completed';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  bool _needsInitialSetup = false;

  bool get requiereConfiguracionInicial => _needsInitialSetup;

  /// Inicializa el servicio leyendo el hash de forma segura.
  /// Si no existe hash, marcamos que la app requiere que el usuario cree una clave.
  Future<void> init() async {
    final storedHash = await _secureStorage.read(key: _adminKey);
    _needsInitialSetup = storedHash == null;
  }

  /// Valida si el PIN/Contraseña suministrado coincide con la clave de administrador.
  /// Usa BCrypt para comparación segura. No permite PINs por defecto ni bypass.
  Future<bool> validarAccesoAdministrador(String password) async {
    try {
      if (password.isEmpty) return false;

      final storedHash = await _secureStorage.read(key: _adminKey);
      if (storedHash == null) {
        _needsInitialSetup = true;
        return false;
      }

      // BCrypt.checkpw es seguro contra timing attacks
      final isMatch = BCrypt.checkpw(password, storedHash);

      if (!isMatch) {
        RegistroApp.debug(
            '[ServicioSeguridad] Acceso rechazado: password incorrecto');
      }

      return isMatch;
    } catch (e) {
      RegistroApp.debug('[ServicioSeguridad] Error validando credenciales: $e');
      return false;
    }
  }

  /// Actualiza la contraseña generando un nuevo hash BCRYPT.
  /// Usa 12 rounds (default) para balance entre seguridad y performance.
  Future<bool> cambiarClaveAdministrador(String nuevaClave) async {
    try {
      // Generar salt (default rounds = ~250ms en mobile)
      final salt = BCrypt.gensalt();

      // Hash con BCrypt
      final newHash = BCrypt.hashpw(nuevaClave, salt);

      await _secureStorage.write(key: _adminKey, value: newHash);
      await _secureStorage.write(key: _setupFlag, value: 'true');
      _needsInitialSetup = false;

      RegistroApp.debug('[ServicioSeguridad] Clave actualizada correctamente');
      return true;
    } catch (e) {
      RegistroApp.debug('[ServicioSeguridad] Error cambiando clave: $e');
      return false;
    }
  }

  /// Indica si es necesario forzar al usuario a configurar la clave admin.
  Future<bool> necesitaOnboardingClave() async {
    final flag = await _secureStorage.read(key: _setupFlag);
    return _needsInitialSetup || flag != 'true';
  }

  // ──────────────────────────────────────────────
  // Lógica de PIN (4–6 dígitos) para Perfiles
  // ──────────────────────────────────────────────

  String _userPinKey(String userId) => 'user_pin_hash_${userId.trim()}';

  /// Indica si el usuario [userId] posee un PIN local hasheado en storage seguro.
  Future<bool> tienePinUsuarioLocal(String userId) async {
    if (userId.trim().isEmpty) return false;
    try {
      final stored = await _secureStorage.read(key: _userPinKey(userId));
      return stored != null && stored.isNotEmpty;
    } catch (e) {
      RegistroApp.warn(
        'Error consultando PIN local de usuario',
        tag: 'SECURITY',
        error: e,
      );
      return false;
    }
  }

  /// Guarda el hash BCrypt del PIN (4 a 6 dígitos) en storage seguro por usuario.
  Future<bool> guardarPinUsuarioLocal(String userId, String pin) async {
    if (userId.trim().isEmpty) return false;
    try {
      final hash = hashearPin(pin);
      await _secureStorage.write(key: _userPinKey(userId), value: hash);
      return true;
    } catch (e) {
      RegistroApp.error(
        'Error guardando PIN local de usuario',
        tag: 'SECURITY',
        error: e,
      );
      return false;
    }
  }

  /// Valida el PIN del usuario [userId] contra su hash BCrypt local.
  Future<bool> validarPinUsuarioLocal(String userId, String pin) async {
    if (userId.trim().isEmpty) return false;
    try {
      final stored = await _secureStorage.read(key: _userPinKey(userId));
      return validarPin(pin, stored);
    } catch (e) {
      RegistroApp.error(
        'Error validando PIN local de usuario',
        tag: 'SECURITY',
        error: e,
      );
      return false;
    }
  }

  /// Valida un PIN de perfil (4–6 dígitos) contra su hash BCrypt almacenado.
  Future<bool> validarPin(String pinSuministrado, String? pinCorrecto) async {
    if (pinCorrecto == null || pinCorrecto.isEmpty) return false;
    final clean = pinSuministrado.replaceAll(RegExp(r'\D'), '');
    if (clean.length < 4 || clean.length > 6) return false;

    if (pinCorrecto.startsWith(r'$2')) {
      try {
        return BCrypt.checkpw(clean, pinCorrecto);
      } catch (e) {
        RegistroApp.error(
          'Error validando PIN hasheado',
          tag: 'SECURITY',
          error: e,
        );
        return false;
      }
    }

    RegistroApp.warn(
      'PIN legacy detectado (texto plano). Migrar a BCrypt.',
      tag: 'SECURITY',
    );
    return clean == pinCorrecto;
  }

  /// Genera un hash BCrypt para un PIN de 4 a 6 dígitos.
  String hashearPin(String pin) {
    final clean = pin.replaceAll(RegExp(r'\D'), '');
    if (clean.length < 4 || clean.length > 6) {
      throw ArgumentError('El PIN debe tener entre 4 y 6 dígitos');
    }
    final salt = BCrypt.gensalt();
    return BCrypt.hashpw(clean, salt);
  }

  /// Ejecuta el protocolo de revocacion remota de dispositivo (Diagrama 15).
  /// Purga claves criptograficas, borra credenciales seguras y desconecta.
  Future<void> ejecutarRevocacionRemota() async {
    try {
      await ServicioCifrado().purgarClaves();
      await _secureStorage.deleteAll();
      RegistroApp.critical(
        'Protocolo de revocacion completado: dispositivo desautorizado',
        tag: 'SECURITY',
      );
    } catch (e, st) {
      RegistroApp.error(
        'Error ejecutando revocacion remota',
        tag: 'SECURITY',
        error: e,
        stackTrace: st,
      );
    }
  }
}
