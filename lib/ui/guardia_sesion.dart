import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../servicios/gestor_sesion.dart';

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
      // Si la huella falló o se canceló, mostramos el campo de PIN alternativo automáticamente
      setState(() => _showPinField = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Autenticación biométrica cancelada o fallida. Puedes usar tu PIN.')),
      );
    }
    if (mounted) setState(() => _unlocking = false);
  }

  Future<void> _onUnlockWithPin() async {
    final pin = _pinCtrl.text;
    if (pin.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, ingresa tu PIN')),
      );
      return;
    }
    setState(() => _unlocking = true);
    final ok = await widget.session.desbloquearConPin(pin);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN incorrecto'), backgroundColor: Colors.redAccent),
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
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline, size: 80, color: Colors.teal),
              const SizedBox(height: 24),
              const Text(
                'BiPenc Protegido',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Bloqueado por inactividad',
                style: TextStyle(color: Colors.white54),
              ),
              const SizedBox(height: 32),
              if (widget.session.biometricoDisponible) ...[
                SizedBox(
                  width: 200,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _unlocking ? null : _onUnlockPressed,
                    icon: const Icon(Icons.fingerprint),
                    label: Text(_unlocking ? 'VERIFICANDO...' : 'USAR HUELLA'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (!_showPinField)
                  TextButton(
                    onPressed: () => setState(() => _showPinField = true),
                    child: const Text('Ingresar con PIN / Clave', style: TextStyle(color: Colors.grey)),
                  ),
              ],
              if (!widget.session.biometricoDisponible || _showPinField) ...[
                Container(
                  constraints: const BoxConstraints(maxWidth: 250),
                  child: Column(
                    children: [
                      TextField(
                        controller: _pinCtrl,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        style: const TextStyle(color: Colors.white, fontSize: 18),
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          hintText: 'PIN / Contraseña',
                          hintStyle: const TextStyle(color: Colors.grey),
                          counterText: '',
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: Colors.grey.shade700),
                          ),
                          focusedBorder: const UnderlineInputBorder(
                            borderSide: BorderSide(color: Colors.teal),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _unlocking ? null : _onUnlockWithPin,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.teal,
                          foregroundColor: Colors.black,
                        ),
                        child: const Text('DESBLOQUEAR'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
