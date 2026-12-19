import 'package:flutter/material.dart';

import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/servicios/servicio_supabase.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Muestra el diálogo obligatorio para reemplazar la contraseña inicial.
///
/// Retorna `true` únicamente si la contraseña se actualizó con éxito.
Future<bool> mostrarDialogoCambioPasswordObligatorio(
  BuildContext context,
) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _DialogoCambioPasswordObligatorio(),
  );
  return ok == true;
}

class _DialogoCambioPasswordObligatorio extends StatefulWidget {
  const _DialogoCambioPasswordObligatorio();

  @override
  State<_DialogoCambioPasswordObligatorio> createState() =>
      _DialogoCambioPasswordObligatorioState();
}

class _DialogoCambioPasswordObligatorioState
    extends State<_DialogoCambioPasswordObligatorio> {
  final TextEditingController _nuevaCtrl = TextEditingController();
  final TextEditingController _confCtrl = TextEditingController();
  String? _errorMsg;
  bool _guardando = false;

  @override
  void dispose() {
    _nuevaCtrl.dispose();
    _confCtrl.dispose();
    super.dispose();
  }

  String? _validarNuevaPassword(String p1, String p2) {
    if (p1.length < 8 || p1 == '123456') {
      return 'Usa al menos 8 caracteres distintos de 123456.';
    }
    if (p1 != p2) return 'Las contraseñas no coinciden.';
    return null;
  }

  Future<void> _guardarPassword() async {
    final p1 = _nuevaCtrl.text.trim();
    final p2 = _confCtrl.text.trim();
    final errorValidacion = _validarNuevaPassword(p1, p2);
    if (errorValidacion != null) {
      setState(() => _errorMsg = errorValidacion);
      return;
    }
    setState(() {
      _guardando = true;
      _errorMsg = null;
    });
    try {
      await ServicioSupabase.actualizarPasswordObligatoria(p1);
      await ServicioSesion().obtenerPerfil(forceRefresh: true);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e, st) {
      RegistroApp.error(
        'Error actualizando contraseña obligatoria',
        tag: 'LOGIN',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _errorMsg = 'No se pudo actualizar: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cambio de contraseña obligatorio'),
      content: _construirContenido(context),
      actions: [_construirBotonActualizar()],
    );
  }

  Widget _construirContenido(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Tu cuenta usa la contraseña inicial (123456). Debes definir una nueva contraseña para continuar.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nuevaCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Nueva contraseña (mín. 8 caracteres)',
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _confCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Confirmar contraseña',
          ),
        ),
        if (_errorMsg != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorMsg!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _construirBotonActualizar() {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onPressed: _guardando ? null : _guardarPassword,
      child: Text(_guardando ? 'Guardando...' : 'Actualizar contraseña'),
    );
  }
}
