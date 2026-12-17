import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:bipenc/ui/diseno/tokens.dart';
import '../../ui/comun/adaptabilidad.dart';
import '../../ui/boton_biometrico.dart';
import '../../servicios/servicio_backend.dart';
import '../../servicios/servicio_supabase.dart';
import '../../servicios/gestor_sesion.dart';
import '../../servicios/servicio_sesion.dart';
import '../../utilidades/registro_app.dart';

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  PackageInfo? _packageInfo;
  final LocalAuthentication _auth = LocalAuthentication();
  bool _isAuthenticating = false;
  bool _hasSession = false;
  bool _isLoading = true;
  bool _biometriaEjecutada = false;
  bool _huellaHabilitada = false;
  final FocusNode _pinFocusNode = FocusNode();

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _pinUnlockCtrl = TextEditingController();
  bool _isProcessingForm = false;
  bool _showPass = false;

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
    _checkSession();
  }

  Future<void> _loadPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    setState(() => _packageInfo = info);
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
          'Sesión activa: ${session!.email ?? session.id}', tag: 'LOGIN');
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
    if (foundation.kIsWeb ||
        !(foundation.defaultTargetPlatform == foundation.TargetPlatform.android ||
            foundation.defaultTargetPlatform == foundation.TargetPlatform.iOS)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Biometría solo disponible en móvil')),
        );
      }
      return;
    }
    try {
      final canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Este dispositivo no tiene huella configurada')),
          );
        }
        return;
      }
      final ok = await _auth.authenticate(
        localizedReason: 'Registra tu huella para acceso rápido opcional',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (ok) {
        await prefs.setBool('huella_habilitada', true);
        if (mounted) {
          setState(() => _huellaHabilitada = true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Huella activada. Tu PIN de 6 dígitos sigue siendo obligatorio como respaldo.'),
              backgroundColor: TokensColor.exito,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo activar huella: $e')),
        );
      }
    }
  }

  Future<void> _authenticateBiometric() async {
    if (_isAuthenticating) return;
    if (foundation.kIsWeb ||
        !(foundation.defaultTargetPlatform == foundation.TargetPlatform.android ||
            foundation.defaultTargetPlatform == foundation.TargetPlatform.iOS)) {
      return;
    }
    try {
      final bool canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) {
        return;
      }
      if (mounted) setState(() => _isAuthenticating = true);
      final authenticated = await _auth.authenticate(
        localizedReason: 'Identifícate para entrar a BiPenc',
        options:
            const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (mounted) setState(() => _isAuthenticating = false);
      if (authenticated && mounted) await _ingresarApp();
    } on PlatformException catch (e) {
      if (mounted) setState(() => _isAuthenticating = false);
      if ([
        'NotAvailable',
        'NotEnrolled',
        'no_fragment_activity',
        'MissingPluginException'
      ].any((c) => e.code.contains(c))) {
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error biométrico: ${e.message}')),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _isAuthenticating = false);
    }
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final dni = _emailCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    setState(() => _isProcessingForm = true);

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

    if (mounted) {
      setState(() => _isProcessingForm = false);
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: TokensColor.error),
        );
      } else {
        await _ingresarApp();
      }
    }
  }

  Future<void> _ingresarApp() async {
    if (!mounted) return;
    if (ServicioSesion().perfil == null) {
      await ServicioSesion().obtenerPerfil(forceRefresh: true);
    }
    if (!mounted) return;
    if (ServicioSesion().perfil == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo cargar tu perfil. Inicia sesión nuevamente.'),
          backgroundColor: TokensColor.error,
        ),
      );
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
                decoration: const InputDecoration(labelText: 'Nueva contraseña (mín. 8 caracteres)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: confCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirmar contraseña'),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(errorMsg!, style: const TextStyle(color: TokensColor.error, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: guardando
                  ? null
                  : () async {
                      final p1 = nuevaCtrl.text.trim();
                      final p2 = confCtrl.text.trim();
                      if (p1.length < 8 || p1 == '123456') {
                        setDlgState(() => errorMsg = 'Usa al menos 8 caracteres distintos de 123456.');
                        return;
                      }
                      if (p1 != p2) {
                        setDlgState(() => errorMsg = 'Las contraseñas no coinciden.');
                        return;
                      }
                      setDlgState(() {
                        guardando = true;
                        errorMsg = null;
                      });
                      try {
                        await ServicioSupabase.actualizarPasswordObligatoria(p1);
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: TokensColor.fondo,
        body: DecoratedBox(
          decoration: BoxDecoration(
            color: TokensColor.fondo,
          ),
        ),
      );
    }

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardVisible = bottomInset > 0;
    final esEscritorio = context.esEscritorio;
    final esTablet = context.esTablet;

    return Scaffold(
      backgroundColor: TokensColor.fondo,
      resizeToAvoidBottomInset: true,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          color: TokensColor.fondo,
        ),
        child: SafeArea(
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.symmetric(
                      horizontal: esEscritorio ? 48 : 24,
                      vertical: keyboardVisible ? 12 : 24,
                    ),
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: constraints.maxHeight),
                      child: IntrinsicHeight(
                        child: Center(
                          child: esEscritorio
                              ? _buildLayoutEscritorio(keyboardVisible)
                              : _buildLayoutMovilTablet(
                                  keyboardVisible,
                                  esTablet: esTablet,
                                ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (_packageInfo != null && !keyboardVisible)
                Positioned(
                  bottom: 16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Text(
                      'v${_packageInfo!.version}+${_packageInfo!.buildNumber} | BiPenc Official',
                      style: const TextStyle(
                        color: TokensColor.textoMuted,
                        fontSize: 11,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLayoutEscritorio(bool keyboardVisible) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1000),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(child: _buildHeroDesktop()),
          const SizedBox(width: 48),
          _buildFormCard(keyboardVisible, maxWidth: 420),
        ],
      ),
    );
  }

  Widget _buildLayoutMovilTablet(
    bool keyboardVisible, {
    required bool esTablet,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (keyboardVisible)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLogoCircular(42),
              const SizedBox(width: 12),
              _buildBrandingTitle(true),
            ],
          )
        else ...[
          _buildBrandingLogo(
            false,
            size: esTablet ? 110 : 96,
          ),
          _buildBrandingTitle(false),
        ],
        SizedBox(height: keyboardVisible ? 12 : (esTablet ? 32 : 24)),
        if (_hasSession)
          _buildSesionBiometrica()
        else
          _buildFormCard(
            keyboardVisible,
            maxWidth: esTablet ? 450 : 390,
          ),
      ],
    );
  }

  Widget _buildBrandingLogo(bool keyboardVisible, {double size = 96}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _buildLogoCircular(size),
    );
  }

  Widget _buildLogoCircular(double size) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: TokensColor.primarioContenedor,
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/logo/logo.png',
          height: size,
          width: size,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  Widget _buildBrandingTitle(bool keyboardVisible) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'BiPenc',
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 4,
                fontSize: keyboardVisible ? 24 : 32,
                color: TokensColor.primario,
              ),
        ),
        if (!keyboardVisible) ...[
          const SizedBox(height: 6),
          Text(
            'Sistema de Ventas',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: TokensColor.textoSecundario,
                  letterSpacing: 2,
                ),
          ),
        ],
      ],
    );
  }

  Widget _buildHeroDesktop() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: TokensColor.primarioContenedor,
            shape: BoxShape.circle,
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/logo/logo.png',
              height: 110,
              width: 110,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'BiPenc Diamond Edition',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: TokensColor.primario,
                letterSpacing: 1.5,
              ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Ecosistema POS & Facturación Offline-First',
          style: TextStyle(
            color: TokensColor.textoSecundario,
            fontSize: 16,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 28),
        _buildFeatureBadge(Icons.wifi_off, 'Operación 100% Offline con SQLite'),
        const SizedBox(height: 12),
        _buildFeatureBadge(Icons.layers, 'Control de Stock Fraccionado'),
        const SizedBox(height: 12),
        _buildFeatureBadge(Icons.receipt_long, 'Emisión Fiscal Integrada SUNAT'),
      ],
    );
  }

  Widget _buildFeatureBadge(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: TokensColor.primario),
        const SizedBox(width: 10),
        Text(text, style: const TextStyle(color: TokensColor.textoSecundario, fontSize: 13)),
      ],
    );
  }

  Widget _buildSesionBiometrica() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BotonBiometrico(
          onTap: _authenticateBiometric,
          isLoading: _isAuthenticating,
        ),
        const SizedBox(height: 16),
        const Text(
          'Toca para ingresar',
          style: TextStyle(color: TokensColor.primario),
        ),
        const SizedBox(height: 24),
        Container(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Column(
            children: [
              const Text(
                'Ingresa tu PIN de 6 dígitos',
                style: TextStyle(
                  color: TokensColor.textoSecundario,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              _buildIndicadoresPin6(),
              const SizedBox(height: 8),
              TextField(
                controller: _pinUnlockCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                style: const TextStyle(
                  color: TokensColor.textoPrimario,
                  letterSpacing: 8,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
                onChanged: (val) {
                  setState(() {});
                  if (val.length == 6 && !_isAuthenticating) {
                    _validarPinDesbloqueo(val);
                  }
                },
                decoration: const InputDecoration(
                  hintText: '• • • • • •',
                  hintStyle: TextStyle(color: TokensColor.textoMuted, letterSpacing: 4),
                  counterText: '',
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: TokensColor.borde),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: TokensColor.bordeFoco),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _isAuthenticating
                    ? null
                    : () => _validarPinDesbloqueo(_pinUnlockCtrl.text.trim()),
                style: FilledButton.styleFrom(
                  backgroundColor: TokensColor.primario,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                ),
                child: const Text('Desbloquear'),
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                value: _huellaHabilitada,
                onChanged: _isAuthenticating ? null : _toggleHuellaOpcional,
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeThumbColor: TokensColor.primario,
                title: const Text(
                  'Usar huella (opcional)',
                  style: TextStyle(color: TokensColor.textoSecundario, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: () async {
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
            _checkSession();
          },
          child: const Text(
            'Cerrar Sesión',
            style: TextStyle(color: TokensColor.textoMuted),
          ),
        ),
      ],
    );
  }

  Widget _buildIndicadoresPin6() {
    final len = _pinUnlockCtrl.text.length;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(6, (i) {
        final filled = i < len;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? TokensColor.primario : Colors.transparent,
            border: Border.all(
              color: filled ? TokensColor.primario : TokensColor.borde,
              width: 1.5,
            ),
          ),
        );
      }),
    );
  }

  Future<void> _validarPinDesbloqueo(String pin) async {
    if (pin.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa tu PIN de 6 dígitos')),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isAuthenticating = true);
    final ok = await context.read<GestorSesion>().desbloquearConPin(pin);
    if (!mounted) return;
    setState(() => _isAuthenticating = false);
    if (ok) {
      _pinUnlockCtrl.clear();
      await _ingresarApp();
    } else {
      _pinUnlockCtrl.clear();
      setState(() {});
      messenger.showSnackBar(
        const SnackBar(
          content: Text('PIN incorrecto'),
          backgroundColor: TokensColor.error,
        ),
      );
    }
  }

  Widget _buildFormCard(bool keyboardVisible, {double maxWidth = 400}) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: keyboardVisible ? 16 : 24,
      ),
      decoration: BoxDecoration(
        color: TokensColor.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TokensColor.borde),
        boxShadow: [
          BoxShadow(
            color: TokensColor.textoPrimario.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!keyboardVisible) ...[
              const Text(
                'Iniciar Sesión',
                style: TextStyle(
                  color: TokensColor.textoPrimario,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
            ],
            _buildInput(
              _emailCtrl,
              'DNI (8 dígitos) o Usuario',
              Icons.badge_outlined,
              type: TextInputType.text,
              validator: (v) {
                final val = (v ?? '').trim();
                if (val.isEmpty) {
                  return 'Ingresa tu DNI o usuario';
                }
                if (RegExp(r'^\d+$').hasMatch(val) && val.length != 8) {
                  return 'El DNI debe tener exactamente 8 dígitos';
                }
                if (val.length < 4 || val.contains(' ')) {
                  return 'Usuario inválido (sin espacios, mín. 4 caracteres)';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _buildInput(
              _passCtrl,
              'Contraseña',
              Icons.lock,
              obscure: !_showPass,
              type: TextInputType.visiblePassword,
              focusNode: _pinFocusNode,
              validator: (v) {
                if ((v ?? '').trim().isEmpty) {
                  return 'Ingresa tu contraseña';
                }
                return null;
              },
              suffix: IconButton(
                icon: Icon(
                  _showPass ? Icons.visibility : Icons.visibility_off,
                  color: TokensColor.textoMuted,
                ),
                onPressed: () => setState(() => _showPass = !_showPass),
              ),
            ),
          SizedBox(height: keyboardVisible ? 16 : 24),
          FilledButton(
            onPressed: _isProcessingForm ? null : _submitForm,
            style: FilledButton.styleFrom(
              backgroundColor: TokensColor.primario,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isProcessingForm
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Ingresar',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildInput(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    bool obscure = false,
    TextInputType? type,
    Widget? suffix,
    FocusNode? focusNode,
    int? maxLength,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: type,
      focusNode: focusNode,
      maxLength: maxLength,
      inputFormatters: formatters,
      validator: validator,
      style: const TextStyle(color: TokensColor.textoPrimario),
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        prefixIcon: Icon(icon, color: TokensColor.textoMuted),
        suffixIcon: suffix,
        labelStyle: const TextStyle(color: TokensColor.textoSecundario),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: TokensColor.borde),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: TokensColor.bordeFoco),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: TokensColor.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: TokensColor.error),
        ),
        filled: true,
        fillColor: TokensColor.superficieElevada,
      ),
    );
  }
}
