import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../servicios/gestor_sesion.dart';
import '../../servicios/servicio_backend.dart';
import '../../servicios/servicio_sesion.dart';
import '../../utilidades/registro_app.dart';
import 'componentes/login/componentes_estado_login.dart';
import 'componentes/login/dialogo_cambio_password_obligatorio.dart';
import 'componentes/login/formulario_credenciales_login.dart';
import 'componentes/login/servicio_biometria_login.dart';

/// Pantalla de inicio de sesión y desbloqueo de sesión de BiPenc POS.
class PantallaLogin extends StatefulWidget {
  /// Crea la pantalla de inicio de sesión y desbloqueo de sesión.
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final ServicioBiometriaLogin _biometria = ServicioBiometriaLogin();
  final FocusNode _pinFocusNode = FocusNode();
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _pinUnlockCtrl = TextEditingController();

  PackageInfo? _packageInfo;
  bool _isAuthenticating = false;
  bool _hasSession = false;
  bool _isLoading = true;
  bool _biometriaEjecutada = false;
  bool _huellaHabilitada = false;
  bool _isProcessingForm = false;
  bool _showPass = false;
  String? _errorMensaje;

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
    _checkSession();
  }

  @override
  void dispose() {
    _pinFocusNode.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _pinUnlockCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _packageInfo = info);
    } catch (e) {
      // Ignora fallo de PackageInfo en plataformas de prueba.
      RegistroApp.debug(
        'PackageInfo no disponible en login: $e',
        tag: 'LOGIN',
      );
    }
  }

  Future<void> _checkSession() async {
    final session = await ServicioBackend.obtenerSesionActual();
    final huellaOk = await _biometria.estaHuellaHabilitada();
    if (session != null && ServicioSesion().perfil == null) {
      await ServicioSesion().obtenerPerfil();
    }
    if (!mounted) return;
    setState(() {
      _hasSession = session != null;
      _huellaHabilitada = huellaOk;
      _isLoading = false;
    });
    _manejarEstadoPostVerificacion(session);
  }

  void _manejarEstadoPostVerificacion(dynamic session) {
    if (_hasSession) {
      RegistroApp.info(
        'Sesión activa: ${session!.email ?? session.id}',
        tag: 'LOGIN',
      );
      if (_huellaHabilitada && !_biometriaEjecutada) {
        _authenticateBiometric();
        _biometriaEjecutada = true;
      }
      return;
    }
    RegistroApp.debug('Sin sesión activa', tag: 'LOGIN');
    ServicioSesion().limpiarSesion();
    Future.microtask(() {
      if (mounted) _pinFocusNode.requestFocus();
    });
  }

  Future<void> _toggleHuellaOpcional(bool activar) async {
    if (!activar) {
      await _biometria.desactivarHuella();
      if (mounted) setState(() => _huellaHabilitada = false);
      return;
    }
    final resultado = await _biometria.activarHuellaOpcional();
    if (!mounted) return;
    if (resultado.exito) {
      setState(() => _huellaHabilitada = true);
    }
    if (resultado.mensaje != null) {
      _mostrarSnack(resultado.mensaje!, colorFondo: resultado.colorFondo);
    }
  }

  void _mostrarSnack(String mensaje, {Color? colorFondo}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: colorFondo),
    );
  }

  Future<void> _authenticateBiometric() async {
    if (_isAuthenticating || !_hasSession || !_biometria.soportaBiometriaMovil()) {
      return;
    }
    final sesion = await ServicioBackend.obtenerSesionActual();
    if (!mounted) return;
    if (sesion == null) {
      setState(() {
        _hasSession = false;
        _errorMensaje =
            'Tu sesión está cerrada. Inicia sesión con tu DNI/usuario y contraseña.';
      });
      return;
    }
    if (!await _biometria.puedeVerificarBiometria() || !mounted) return;
    setState(() => _isAuthenticating = true);
    final resultado = await _biometria.autenticarSesion();
    if (!mounted) return;
    setState(() => _isAuthenticating = false);
    if (resultado.exito) {
      await _ingresarApp();
    } else if (resultado.mensaje != null) {
      _mostrarSnack(resultado.mensaje!);
    }
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isProcessingForm = true;
      _errorMensaje = null;
    });
    final error = await _autenticarCredenciales(
      _emailCtrl.text.trim(),
      _passCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _isProcessingForm = false;
      _errorMensaje = error;
    });
    if (error == null) await _ingresarApp();
  }

  Future<String?> _autenticarCredenciales(String dni, String pass) async {
    try {
      final res = await ServicioBackend.iniciarSesion(dni, pass);
      if (res == null) return 'Error inesperado en el inicio de sesión.';
      final perfil = await ServicioSesion().obtenerPerfil(forceRefresh: true);
      if (perfil == null) {
        return 'Cuenta desactivada. Contacta al administrador.';
      }
      _checkSession();
      return null;
    } on AuthException catch (e) {
      RegistroApp.error('Error Auth: ${e.message}', tag: 'LOGIN');
      return e.message;
    } catch (e) {
      RegistroApp.error('Error general', tag: 'LOGIN', error: e);
      return 'No se pudo conectar al servidor. Verifica tu conexión.';
    }
  }

  Future<void> _ingresarApp() async {
    if (!mounted) return;
    final sesion = await ServicioBackend.obtenerSesionActual();
    if (!mounted) return;
    if (sesion == null && ServicioBackend.usuarioActualId == null) {
      ServicioSesion().limpiarSesion();
      setState(() {
        _hasSession = false;
        _errorMensaje =
            'Tu sesión está cerrada. Inicia sesión con tu DNI/usuario y contraseña.';
      });
      return;
    }
    if (ServicioSesion().perfil == null) {
      await ServicioSesion().obtenerPerfil(forceRefresh: true);
    }
    if (!mounted) return;
    final perfil = ServicioSesion().perfil;
    if (perfil == null || perfil.id == 'guest') {
      ServicioSesion().limpiarSesion();
      setState(() {
        _errorMensaje =
            'No se pudo validar tu perfil. Inicia sesión nuevamente.';
      });
      return;
    }
    if (ServicioSesion().perfil?.requiereCambioPassword == true) {
      final cambioOk = await mostrarDialogoCambioPasswordObligatorio(context);
      if (!mounted || !cambioOk) return;
    }
    context.read<GestorSesion>().marcarSesionAutenticada();
    context.go('/');
  }

  Future<void> _validarPinDesbloqueo(String pin) async {
    if (pin.length != 6) {
      setState(() => _errorMensaje = 'Ingresa tu PIN de 6 dígitos');
      return;
    }
    setState(() {
      _isAuthenticating = true;
      _errorMensaje = null;
    });
    final ok = await context.read<GestorSesion>().desbloquearConPin(pin);
    if (!mounted) return;
    setState(() => _isAuthenticating = false);
    _pinUnlockCtrl.clear();
    if (ok) {
      await _ingresarApp();
    } else {
      setState(() => _errorMensaje = 'PIN incorrecto');
    }
  }

  Future<void> _cerrarSesionActiva() async {
    await context.read<GestorSesion>().cerrarSesion();
    ServicioSesion().limpiarSesion();
    try {
      await ServicioBackend.cerrarSesion();
    } catch (e, st) {
      RegistroApp.warn(
        'Error cerrando sesión en backend remoto',
        tag: 'AUTH',
        error: e,
        stackTrace: st,
      );
    }
    await _checkSession();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (_isLoading) {
      return Scaffold(backgroundColor: tema.scaffoldBackgroundColor);
    }
    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,
      body: ContenedorLayoutLogin(
        version: _packageInfo?.version,
        child: _construirCuerpoPrincipal(),
      ),
    );
  }

  Widget _construirCuerpoPrincipal() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CabeceraEstadoLogin(hasSession: _hasSession),
        const SizedBox(height: 24),
        if (_hasSession)
          PanelSesionActivaLogin(
            pinController: _pinUnlockCtrl,
            isAuthenticating: _isAuthenticating,
            huellaHabilitada: _huellaHabilitada,
            errorMensaje: _errorMensaje,
            onPinChanged: _manejarCambioPin,
            onDesbloquear: () =>
                _validarPinDesbloqueo(_pinUnlockCtrl.text.trim()),
            onBiometria: _authenticateBiometric,
            onToggleHuella: _toggleHuellaOpcional,
            onCerrarSesion: _cerrarSesionActiva,
          )
        else
          FormularioCredencialesLogin(
            formKey: _formKey,
            emailCtrl: _emailCtrl,
            passCtrl: _passCtrl,
            pinFocusNode: _pinFocusNode,
            showPass: _showPass,
            isProcessingForm: _isProcessingForm,
            errorMensaje: _errorMensaje,
            huellaHabilitada: _huellaHabilitada,
            isAuthenticating: _isAuthenticating,
            onTogglePass: () => setState(() => _showPass = !_showPass),
            onSubmit: _submitForm,
            onBiometria: _authenticateBiometric,
          ),
      ],
    );
  }

  void _manejarCambioPin(String val) {
    setState(() => _errorMensaje = null);
    if (val.length == 6 && !_isAuthenticating) {
      _validarPinDesbloqueo(val);
    }
  }
}
