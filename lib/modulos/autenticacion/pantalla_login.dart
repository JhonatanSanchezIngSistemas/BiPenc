import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../servicios/gestor_sesion.dart';
import '../../servicios/servicio_backend.dart';
import '../../servicios/servicio_sesion.dart';
import '../../servicios/servicio_supabase.dart';
import '../../utilidades/registro_app.dart';
import 'componentes/componentes_login.dart';

/// Pantalla de inicio de sesión y desbloqueo de sesión de BiPenc POS.
class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final LocalAuthentication _auth = LocalAuthentication();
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
    } catch (_) {
      // Ignora fallo de PackageInfo en plataformas de prueba.
    }
  }

  Future<void> _checkSession() async {
    final session = await ServicioBackend.obtenerSesionActual();
    final prefs = await SharedPreferences.getInstance();
    final huellaOk = prefs.getBool('huella_habilitada') ?? false;
    if (session != null && ServicioSesion().perfil == null) {
      await ServicioSesion().obtenerPerfil();
    }
    if (!mounted) return;
    setState(() {
      _hasSession = session != null;
      _huellaHabilitada = huellaOk;
      _isLoading = false;
    });

    if (_hasSession) {
      RegistroApp.info(
        'Sesión activa: ${session!.email ?? session.id}',
        tag: 'LOGIN',
      );
      if (_huellaHabilitada && !_biometriaEjecutada) {
        _authenticateBiometric();
        _biometriaEjecutada = true;
      }
    } else {
      RegistroApp.debug('Sin sesión activa', tag: 'LOGIN');
      ServicioSesion().limpiarSesion();
      Future.microtask(() => _pinFocusNode.requestFocus());
    }
  }

  Future<void> _toggleHuellaOpcional(bool activar) async {
    final prefs = await SharedPreferences.getInstance();
    if (!activar) {
      await prefs.setBool('huella_habilitada', false);
      if (mounted) setState(() => _huellaHabilitada = false);
      return;
    }
    if (!_soportaBiometriaMovil()) {
      _mostrarSnack('Biometría solo disponible en móvil');
      return;
    }
    try {
      final canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) {
        _mostrarSnack('Este dispositivo no tiene huella configurada');
        return;
      }
      final ok = await _auth.authenticate(
        localizedReason: 'Registra tu huella para acceso rápido opcional',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      if (!ok || !mounted) return;
      await prefs.setBool('huella_habilitada', true);
      if (!mounted) return;
      setState(() => _huellaHabilitada = true);
      _mostrarSnack(
        'Huella activada. Tu PIN de 6 dígitos sigue siendo obligatorio como respaldo.',
        colorFondo: TokensColor.exito,
      );
    } catch (e) {
      _mostrarSnack('No se pudo activar huella: $e');
    }
  }

  bool _soportaBiometriaMovil() {
    if (foundation.kIsWeb) return false;
    return foundation.defaultTargetPlatform == foundation.TargetPlatform.android ||
        foundation.defaultTargetPlatform == foundation.TargetPlatform.iOS;
  }

  void _mostrarSnack(String mensaje, {Color? colorFondo}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: colorFondo),
    );
  }

  Future<void> _authenticateBiometric() async {
    if (_isAuthenticating || !_soportaBiometriaMovil()) return;
    try {
      final bool canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) return;
      if (mounted) setState(() => _isAuthenticating = true);
      final authenticated = await _auth.authenticate(
        localizedReason: 'Identifícate para entrar a BiPenc',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      if (mounted) setState(() => _isAuthenticating = false);
      if (authenticated && mounted) await _ingresarApp();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _isAuthenticating = false);
      const codigosIgnorados = [
        'NotAvailable',
        'NotEnrolled',
        'no_fragment_activity',
        'MissingPluginException',
      ];
      if (codigosIgnorados.any((c) => e.code.contains(c))) return;
      _mostrarSnack('Error biométrico: ${e.message}');
    } catch (_) {
      if (mounted) setState(() => _isAuthenticating = false);
    }
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final dni = _emailCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    setState(() {
      _isProcessingForm = true;
      _errorMensaje = null;
    });

    String? error;
    try {
      final res = await ServicioBackend.iniciarSesion(dni, pass);
      if (res == null) {
        error = 'Error inesperado en el inicio de sesión.';
      } else {
        final perfil = await ServicioSesion().obtenerPerfil(forceRefresh: true);
        if (perfil == null) {
          error = 'Cuenta desactivada. Contacta al administrador.';
        } else {
          _checkSession();
        }
      }
    } on AuthException catch (e) {
      error = e.message;
      RegistroApp.error('Error Auth: ${e.message}', tag: 'LOGIN');
    } catch (e) {
      error = 'No se pudo conectar al servidor. Verifica tu conexión.';
      RegistroApp.error('Error general', tag: 'LOGIN', error: e);
    }

    if (!mounted) return;
    setState(() {
      _isProcessingForm = false;
      _errorMensaje = error;
    });
    if (error == null) {
      await _ingresarApp();
    }
  }

  Future<void> _ingresarApp() async {
    if (!mounted) return;
    if (ServicioSesion().perfil == null) {
      await ServicioSesion().obtenerPerfil(forceRefresh: true);
    }
    if (!mounted) return;
    if (ServicioSesion().perfil == null) {
      setState(() {
        _errorMensaje =
            'No se pudo cargar tu perfil. Inicia sesión nuevamente.';
      });
      return;
    }
    if (ServicioSesion().perfil?.requiereCambioPassword == true) {
      final cambioOk = await _solicitarCambioPasswordObligatorio();
      if (!mounted || !cambioOk) return;
    }
    context.read<GestorSesion>().marcarSesionAutenticada();
    context.go('/');
  }

  Future<bool> _solicitarCambioPasswordObligatorio() async {
    final nuevaCtrl = TextEditingController();
    final confCtrl = TextEditingController();
    String? errorMsg;
    bool guardando = false;

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Cambio de contraseña obligatorio'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Tu cuenta usa la contraseña inicial (123456). Debes definir una nueva contraseña para continuar.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nuevaCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nueva contraseña (mín. 8 caracteres)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: confCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirmar contraseña',
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  errorMsg!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: guardando
                  ? null
                  : () async {
                      final p1 = nuevaCtrl.text.trim();
                      final p2 = confCtrl.text.trim();
                      if (p1.length < 8 || p1 == '123456') {
                        setDlgState(
                          () => errorMsg =
                              'Usa al menos 8 caracteres distintos de 123456.',
                        );
                        return;
                      }
                      if (p1 != p2) {
                        setDlgState(
                          () => errorMsg = 'Las contraseñas no coinciden.',
                        );
                        return;
                      }
                      setDlgState(() {
                        guardando = true;
                        errorMsg = null;
                      });
                      try {
                        await ServicioSupabase.actualizarPasswordObligatoria(
                          p1,
                        );
                        await ServicioSesion().obtenerPerfil(forceRefresh: true);
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDlgState(() {
                          guardando = false;
                          errorMsg = 'No se pudo actualizar: $e';
                        });
                      }
                    },
              child: Text(guardando ? 'Guardando...' : 'Actualizar contraseña'),
            ),
          ],
        ),
      ),
    );
    nuevaCtrl.dispose();
    confCtrl.dispose();
    return ok == true;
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
    if (ok) {
      _pinUnlockCtrl.clear();
      await _ingresarApp();
    } else {
      _pinUnlockCtrl.clear();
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
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(0, double.infinity),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _construirCuerpoPrincipal(),
                        const SizedBox(height: 24),
                        _construirPie(),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _construirCuerpoPrincipal() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CabeceraMarcaLogin(),
        const SizedBox(height: 28),
        Text(
          _hasSession ? 'Sesión activa' : 'Inicia sesión',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: cs.primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _hasSession
              ? 'Desbloquea tu terminal para continuar operando.'
              : 'Accede a la operación de tu tienda.',
          style: TextStyle(
            fontSize: 14,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        if (_hasSession)
          _construirPanelSesion()
        else
          _construirFormularioLogin(),
      ],
    );
  }

  Widget _construirPanelSesion() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_errorMensaje != null) ...[
          BannerErrorLogin(mensaje: _errorMensaje!),
          const SizedBox(height: 16),
        ],
        PanelDesbloqueoSesion(
          pinController: _pinUnlockCtrl,
          isAuthenticating: _isAuthenticating,
          huellaHabilitada: _huellaHabilitada,
          onPinChanged: (val) {
            setState(() => _errorMensaje = null);
            if (val.length == 6 && !_isAuthenticating) {
              _validarPinDesbloqueo(val);
            }
          },
          onDesbloquear: () =>
              _validarPinDesbloqueo(_pinUnlockCtrl.text.trim()),
          onBiometria: _authenticateBiometric,
          onToggleHuella: _toggleHuellaOpcional,
          onCerrarSesion: _cerrarSesionActiva,
        ),
      ],
    );
  }

  Widget _construirFormularioLogin() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _construirCampoDni(),
          const SizedBox(height: 16),
          _construirCampoPassword(),
          if (_errorMensaje != null) ...[
            const SizedBox(height: 16),
            BannerErrorLogin(mensaje: _errorMensaje!),
          ],
          const SizedBox(height: 20),
          _construirBotonIniciarSesion(),
          const SizedBox(height: 16),
          const NotaPrimerIngresoLogin(),
          if (_huellaHabilitada) ...[
            const SizedBox(height: 12),
            BotonBiometriaLogin(
              onPressed: _authenticateBiometric,
              cargando: _isAuthenticating,
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirCampoDni() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DNI (8 dígitos)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _emailCtrl,
          keyboardType: TextInputType.text,
          style: TextStyle(color: cs.onSurface, fontSize: 14),
          validator: _validarDniOUsuario,
          decoration: _decoracionInput(hint: 'Ingresa tu DNI o usuario'),
        ),
      ],
    );
  }

  String? _validarDniOUsuario(String? v) {
    final val = (v ?? '').trim();
    if (val.isEmpty) return 'Ingresa tu DNI o usuario';
    if (RegExp(r'^\d+$').hasMatch(val) && val.length != 8) {
      return 'El DNI debe tener exactamente 8 dígitos';
    }
    if (val.length < 4 || val.contains(' ')) {
      return 'Usuario inválido (sin espacios, mín. 4 caracteres)';
    }
    return null;
  }

  Widget _construirCampoPassword() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Contraseña',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _passCtrl,
                obscureText: !_showPass,
                keyboardType: TextInputType.visiblePassword,
                focusNode: _pinFocusNode,
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 14,
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Ingresa tu contraseña' : null,
                decoration: _decoracionInput(hint: '••••••••'),
              ),
            ),
            const SizedBox(width: 8),
            _construirBotonVisibilidadPassword(),
          ],
        ),
      ],
    );
  }

  Widget _construirBotonVisibilidadPassword() {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 48,
      height: 48,
      child: Material(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _showPass = !_showPass),
          child: Icon(
            _showPass
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 20,
            color: cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  InputDecoration _decoracionInput({required String hint}) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
      filled: true,
      fillColor: cs.surface,
      constraints: const BoxConstraints(minHeight: 48),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.error, width: 1.5),
      ),
    );
  }

  Widget _construirBotonIniciarSesion() {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: _isProcessingForm ? null : _submitForm,
        style: FilledButton.styleFrom(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: _isProcessingForm
            ? SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: cs.onPrimary,
                ),
              )
            : const Text(
                'Iniciar Sesión',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _construirPie() {
    final cs = Theme.of(context).colorScheme;
    final version = _packageInfo != null
        ? ' · v${_packageInfo!.version}'
        : '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PieAccesoSeguroLogin(),
        if (version.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'BiPenc POS$version',
            style: TextStyle(
              fontSize: 11,
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
