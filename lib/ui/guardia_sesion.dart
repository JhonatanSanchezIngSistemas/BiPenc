import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../servicios/gestor_sesion.dart';
import '../servicios/servicio_seguridad.dart';
import 'diseno/tokens.dart';
import 'diseno/componentes_base.dart';

/// Constitución BiPenc — Artículo 1
/// Widget que envuelve la app y muestra una pantalla de bloqueo 
/// si GestorSesion detecta inactividad > 15 min.
class GuardiaSesion extends StatelessWidget {
  final Widget child;

  const GuardiaSesion({super.key, required this.child});

  void _registrarActividad(GestorSesion session) {
    if (!session.bloqueado) session.registrarActividad();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<GestorSesion>(
      builder: (context, session, _) {
        if (session.bloqueado) {
          return _PantallaBloqueo(session: session);
        }
        return Listener(
          onPointerDown: (_) => _registrarActividad(session),
          onPointerMove: (_) => _registrarActividad(session),
          onPointerSignal: (_) => _registrarActividad(session),
          behavior: HitTestBehavior.translucent,
          child: child,
        );
      },
    );
  }
}

class _PantallaBloqueo extends StatefulWidget {
  final GestorSesion session;
  const _PantallaBloqueo({required this.session});

  @override
  State<_PantallaBloqueo> createState() => _PantallaBloqueoState();
}

class _PantallaBloqueoState extends State<_PantallaBloqueo> {
  bool _unlocking = false;
  final _pinCtrl = TextEditingController();
  bool _showPinField = false;

  Future<void> _onUnlockPressed() async {
    if (_unlocking) return;
    setState(() => _unlocking = true);
    final ok = await widget.session.desbloquear();
    if (!ok && mounted) {
      setState(() => _showPinField = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Autenticación biométrica no completada. Ingresa tu PIN.'),
          backgroundColor: TokensColor.advertencia,
        ),
      );
    }
    if (mounted) setState(() => _unlocking = false);
  }

  Future<void> _onUnlockWithPin() async {
    final pin = _pinCtrl.text.trim();
    if (pin.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, ingresa tu PIN'),
          backgroundColor: TokensColor.advertencia,
        ),
      );
      return;
    }
    setState(() => _unlocking = true);
    final ok = await widget.session.desbloquearConPin(pin);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PIN incorrecto o no cumple mínimo de 4 dígitos'),
          backgroundColor: TokensColor.error,
        ),
      );
    }
    if (mounted) setState(() => _unlocking = false);
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final esSetup = ServicioSeguridad().requiereConfiguracionInicial;

    return Scaffold(
      backgroundColor: TokensColor.fondo,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: TokensEspacio.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: TarjetaBiPenc(
              padding: const EdgeInsets.all(TokensEspacio.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: TokensColor.primario.withAlpha(25),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: TokensColor.primario.withAlpha(80),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      Icons.lock_rounded,
                      size: TokensIcono.lg,
                      color: TokensColor.primario,
                    ),
                  ),
                  const SizedBox(height: TokensEspacio.md),
                  Text(
                    esSetup ? 'Configuración de PIN' : 'BiPenc Protegido',
                    style: TokensTipografia.titulo,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: TokensEspacio.xs),
                  Text(
                    esSetup
                        ? 'Crea un PIN de acceso (4-6 dígitos) para la terminal'
                        : 'Sesión bloqueada por inactividad',
                    style: TokensTipografia.cuerpoSecundario,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: TokensEspacio.lg),
                  if (widget.session.biometricoDisponible) ...[
                    SizedBox(
                      width: double.infinity,
                      child: BotonBiPenc(
                        texto: _unlocking ? 'VERIFICANDO...' : 'USAR HUELLA',
                        icono: Icons.fingerprint_rounded,
                        onPressed: _unlocking ? null : _onUnlockPressed,
                      ),
                    ),
                    const SizedBox(height: TokensEspacio.sm),
                    if (!_showPinField)
                      TextButton(
                        onPressed: () => setState(() => _showPinField = true),
                        child: Text(
                          'Ingresar con PIN',
                          style: TokensTipografia.cuerpoSecundario.copyWith(
                            color: TokensColor.primario,
                          ),
                        ),
                      ),
                  ],
                  if (!widget.session.biometricoDisponible || _showPinField || esSetup) ...[
                    TextField(
                      controller: _pinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      style: TokensTipografia.titulo.copyWith(
                        letterSpacing: 8,
                      ),
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        hintText: '••••••',
                        hintStyle: TextStyle(
                          color: TokensColor.textoMuted.withAlpha(120),
                          letterSpacing: 8,
                        ),
                        counterText: '',
                        filled: true,
                        fillColor: TokensColor.superficieElevada,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: TokensEspacio.md,
                          horizontal: TokensEspacio.md,
                        ),
                        border: const OutlineInputBorder(
                          borderRadius: TokensRadio.md,
                          borderSide: BorderSide(color: TokensColor.borde),
                        ),
                        enabledBorder: const OutlineInputBorder(
                          borderRadius: TokensRadio.md,
                          borderSide: BorderSide(color: TokensColor.borde),
                        ),
                        focusedBorder: const OutlineInputBorder(
                          borderRadius: TokensRadio.md,
                          borderSide: BorderSide(
                            color: TokensColor.primario,
                            width: 1.5,
                          ),
                        ),
                      ),
                      onSubmitted: (_) => _onUnlockWithPin(),
                    ),
                    const SizedBox(height: TokensEspacio.md),
                    SizedBox(
                      width: double.infinity,
                      child: BotonBiPenc(
                        texto: esSetup ? 'GUARDAR Y ENTRAR' : 'DESBLOQUEAR',
                        icono: Icons.arrow_forward_rounded,
                        cargando: _unlocking,
                        onPressed: _unlocking ? null : _onUnlockWithPin,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
