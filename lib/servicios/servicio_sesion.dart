import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../datos/modelos/perfil.dart';
import '../utilidades/registro_app.dart';
import 'servicio_backend.dart';
import 'servicio_db_local.dart';

/// Singleton que mantiene el perfil del usuario en memoria.
/// Evita múltiples llamadas a Supabase para obtener el mismo perfil.
class ServicioSesion extends ChangeNotifier {
  // ── Singleton ──
  static final ServicioSesion _instance = ServicioSesion._();
  factory ServicioSesion() => _instance;
  ServicioSesion._();

  static const String _cachePerfilKey = 'cached_perfil_v1';
  Perfil? _perfil;
  bool _isLoading = false;

  Perfil? get perfil => _perfil;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _perfil != null;

  /// Rol del usuario actual (String vacío si no hay sesión)
  String get rol => _normalizeRole(_perfil?.rol ?? '');

  /// ¿Puede gestionar (eliminar/administrar) productos?
  bool get puedeGestionarProductos => rol == RolesApp.admin;

  /// ¿Puede crear o editar productos en Inventario? (ADMIN o ALMACEN)
  bool get puedeEditarCatalogo =>
      rol == RolesApp.admin || rol == RolesApp.almacen;

  /// ¿Puede acceder a módulo de auditoría?
  bool get puedeAuditaria => rol == RolesApp.admin;

  /// ¿Puede anular comprobantes? (ADMIN, CAJERO o permiso delegado por ADMIN)
  bool get puedeAnularVentas =>
      rol == RolesApp.admin ||
      rol == 'CAJERO' ||
      (_perfil?.puedeAnular ?? false);

  /// ¿Puede ver ventas?
  bool get puedeVender => true; // todos los roles pueden vender

  /// Carga el perfil desde Supabase y lo cachea en memoria.
  /// Si ya está cargado, retorna inmediatamente el cacheado.
  Future<Perfil?> obtenerPerfil({bool forceRefresh = false}) async {
    if (_perfil != null && !forceRefresh) return _perfil;

    _isLoading = true;
    notifyListeners();

    try {
      final sesion = await ServicioBackend.obtenerSesionActual();
      if (sesion == null) {
        RegistroApp.warn(
          'Intento de cargar perfil sin sesión activa; bloqueado.',
          tag: 'SESSION',
        );
        _perfil = null;
        return null;
      }
      Perfil? p = await ServicioBackend.obtenerPerfil();

      // Si falló red/DNS, usar perfil cacheado antes de intentar recuperación lenta
      if (p == null) {
        final cached = await _leerPerfilCacheado();
        if (cached != null) {
          RegistroApp.warn(
            'Usando perfil cacheado offline (${cached.alias} / ${cached.rol})',
            tag: 'SESSION',
          );
          _perfil = cached;
          return _perfil;
        }
        RegistroApp.warning('Perfil no encontrado, activando modo auto-creación',
            tag: 'SESSION');
        p = await ServicioBackend.crearPerfilDeRecuperacion();
      }

      await _purgarPinLocalResidual();
      if (p != null) {
        final estado = p.estado.toUpperCase();
        if (estado != 'ACTIVO') {
          RegistroApp.warn(
              'Cuenta inactiva detectada. Cerrando sesión.',
              tag: 'SESSION');
          await ServicioBackend.cerrarSesion();
          _perfil = null;
          _isLoading = false;
          notifyListeners();
          return null;
        }
        _perfil = Perfil(
          id: p.id,
          nombre: p.nombre,
          apellido: p.apellido,
          alias: p.alias,
          rol: _normalizeRole(p.rol),
          estado: p.estado,
          deviceId: p.deviceId,
          dni: p.dni,
          fechaNacimiento: p.fechaNacimiento,
          telefono: p.telefono,
          perfilCompletado: p.perfilCompletado,
          puedeAnular: p.puedeAnular,
          requiereCambioPassword: p.requiereCambioPassword,
        );
        unawaited(_guardarPerfilCacheado(_perfil!));
        unawaited(ServicioDbLocal.logAudit(
          accion: 'LOGIN',
          usuario: _perfil?.alias,
          detalle: 'Rol ${_perfil?.rol}',
        ));
      } else {
        RegistroApp.warn(
          'Perfil no encontrado para sesión activa; acceso bloqueado.',
          tag: 'SESSION',
        );
        _perfil = null;
      }
      RegistroApp.info(
          'Perfil activo: alias=${_perfil?.alias} rol=${_perfil?.rol}',
          tag: 'SESSION');
    } catch (e) {
      RegistroApp.error('Error cargando perfil', tag: 'SESSION', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }

    return _perfil;
  }

  /// Limpia la sesión local y cierra sesión en el backend.
  Future<void> logoutCompleto() async {
    try {
      await ServicioBackend.cerrarSesion();
    } catch (e) {
      RegistroApp.error('Error cerrando sesión en backend', error: e);
    } finally {
      _perfil = null;
      unawaited(_limpiarPerfilCacheado());
      notifyListeners();
      RegistroApp.info('Sesión y estado limpiados permanentemente', tag: 'SESSION');
      unawaited(ServicioDbLocal.logAudit(
        accion: 'LOGOUT',
        usuario: 'guest',
        detalle: 'Logout sincronizado completo',
      ));
    }
  }

  Future<void> _purgarPinLocalResidual() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacyKey = ['perfil', 'pin', 'acceso', 'cifrado'].join('_');
      await prefs.remove(legacyKey);
    } catch (e) {
      RegistroApp.warn(
        'No se pudo purgar caché residual de PIN local',
        tag: 'SESSION',
        error: e,
      );
    }
  }

  /// Limpia la sesión (al hacer sign out).
  void limpiarSesion() {
    _perfil = null;
    unawaited(_limpiarPerfilCacheado());
    unawaited(_purgarPinLocalResidual());
    notifyListeners();
    RegistroApp.info('Sesión limpiada localmente', tag: 'SESSION');
  }

  Future<void> _guardarPerfilCacheado(Perfil perfil) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachePerfilKey, jsonEncode(perfil.toMap()));
    } catch (e, st) {
      RegistroApp.warn(
        'Error guardando caché local de perfil',
        tag: 'SESSION',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<Perfil?> _leerPerfilCacheado() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachePerfilKey);
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final p = Perfil.fromMap(map);
      return p.id.isEmpty ? null : p;
    } catch (e, st) {
      RegistroApp.warn(
        'Error leyendo caché local de perfil',
        tag: 'SESSION',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  Future<void> _limpiarPerfilCacheado() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cachePerfilKey);
    } catch (e, st) {
      RegistroApp.warn(
        'Error limpiando caché local de perfil',
        tag: 'SESSION',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Establece un perfil administrativo local para acceso offline o maestro.
  void establecerPerfilLocalAdmin() {
    _perfil = const Perfil(
      id: 'local_admin',
      nombre: 'Administrador',
      apellido: 'Master',
      alias: 'ADMIN',
      rol: RolesApp.admin,
      estado: 'ACTIVO',
    );
    notifyListeners();
    RegistroApp.info('Perfil de Administrador local establecido', tag: 'SESSION');
  }

  String _normalizeRole(String raw) {
    final upper = raw.toUpperCase();
    if (upper == 'ADMIN' || upper == 'SERVER') return RolesApp.admin;
    if (upper == 'ALMACEN') return RolesApp.almacen;
    if (upper == 'USER' || upper == 'VENTAS') return RolesApp.ventas;
    return RolesApp.ventas;
  }
}

/// Constantes de roles del sistema BiPenc.
class RolesApp {
  RolesApp._();
  static const String server = 'SERVER';
  static const String admin = 'ADMIN';
  static const String almacen = 'ALMACEN';
  static const String ventas = 'VENTAS';

  static const List<String> todos = [server, admin, almacen, ventas];
}
