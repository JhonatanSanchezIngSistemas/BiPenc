import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bipenc/utilidades/registro_app.dart';

/// Resultado de una operación biométrica de acceso o enrolamiento.
class ResultadoBiometria {
  /// Crea un resultado de autenticación biométrica.
  const ResultadoBiometria({
    required this.exito,
    this.mensaje,
    this.colorFondo,
  });

  /// Indica si la autenticación biométrica fue aprobada.
  final bool exito;

  /// Mensaje opcional para mostrar al usuario mediante notificación.
  final String? mensaje;

  /// Color opcional de fondo para la notificación.
  final Color? colorFondo;
}

/// Servicio encargado de gestionar biometría móvil y preferencia de huella.
class ServicioBiometriaLogin {
  /// Crea el servicio biométrico con una instancia opcional de [LocalAuthentication].
  ServicioBiometriaLogin({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  static const String _claveHuella = 'huella_habilitada';
  static const List<String> _codigosIgnorados = [
    'NotAvailable',
    'NotEnrolled',
    'no_fragment_activity',
    'MissingPluginException',
  ];

  final LocalAuthentication _auth;

  /// Indica si la plataforma actual admite biometría móvil (Android/iOS).
  bool soportaBiometriaMovil() {
    if (foundation.kIsWeb) return false;
    return foundation.defaultTargetPlatform ==
            foundation.TargetPlatform.android ||
        foundation.defaultTargetPlatform == foundation.TargetPlatform.iOS;
  }

  /// Lee si el usuario habilitó previamente el desbloqueo con huella.
  Future<bool> estaHuellaHabilitada() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_claveHuella) ?? false;
  }

  /// Desactiva la preferencia persistida de acceso con huella.
  Future<void> desactivarHuella() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_claveHuella, false);
  }

  /// Verifica si el dispositivo cuenta con biometría configurada.
  Future<bool> puedeVerificarBiometria() => _auth.canCheckBiometrics;

  /// Solicita registro biométrico opcional y persiste la preferencia si se aprueba.
  Future<ResultadoBiometria> activarHuellaOpcional() async {
    if (!soportaBiometriaMovil()) {
      return const ResultadoBiometria(
        exito: false,
        mensaje: 'Biometría solo disponible en móvil',
      );
    }
    try {
      final canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) {
        return const ResultadoBiometria(
          exito: false,
          mensaje: 'Este dispositivo no tiene huella configurada',
        );
      }
      final ok = await _ejecutarAutenticacion(
        'Registra tu huella para acceso rápido opcional',
      );
      if (!ok) return const ResultadoBiometria(exito: false);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_claveHuella, true);
      return const ResultadoBiometria(
        exito: true,
        mensaje:
            'Huella activada. Tu PIN de 6 dígitos sigue siendo obligatorio como respaldo.',
        colorFondo: TokensColor.exito,
      );
    } catch (e, st) {
      RegistroApp.error(
        'Error activando autenticación biométrica',
        tag: 'LOGIN',
        error: e,
        stackTrace: st,
      );
      return ResultadoBiometria(
        exito: false,
        mensaje: 'No se pudo activar huella: $e',
      );
    }
  }

  /// Ejecuta la verificación biométrica para desbloquear la sesión actual.
  Future<ResultadoBiometria> autenticarSesion() async {
    try {
      final ok = await _ejecutarAutenticacion(
        'Identifícate para entrar a BiPenc',
      );
      return ResultadoBiometria(exito: ok);
    } on PlatformException catch (e, st) {
      RegistroApp.warn(
        'Error de plataforma en autenticación biométrica (${e.code})',
        tag: 'LOGIN',
        error: e,
        stackTrace: st,
      );
      if (_codigosIgnorados.any((c) => e.code.contains(c))) {
        return const ResultadoBiometria(exito: false);
      }
      return ResultadoBiometria(
        exito: false,
        mensaje: 'Error biométrico: ${e.message}',
      );
    } catch (e, st) {
      RegistroApp.warn(
        'Error inesperado en autenticación biométrica',
        tag: 'LOGIN',
        error: e,
        stackTrace: st,
      );
      return const ResultadoBiometria(exito: false);
    }
  }

  Future<bool> _ejecutarAutenticacion(String razon) {
    return _auth.authenticate(
      localizedReason: razon,
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: true,
      ),
    );
  }
}
