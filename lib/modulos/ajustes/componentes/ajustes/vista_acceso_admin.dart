import 'package:flutter/material.dart';

/// Vista de compuerta que solicita el PIN de administrador antes de
/// mostrar los ajustes del negocio.
class VistaAccesoAdmin extends StatelessWidget {
  /// Crea la vista de validación del PIN administrativo.
  const VistaAccesoAdmin({
    super.key,
    required this.pinController,
    required this.validando,
    required this.onIngresar,
    required this.onVerLogs,
  });

  /// Controlador del campo de texto del PIN.
  final TextEditingController pinController;

  /// Indica si existe una validación en curso.
  final bool validando;

  /// Callback ejecutado al enviar o presionar Ingresar.
  final VoidCallback onIngresar;

  /// Callback para abrir la pantalla de logs de diagnóstico.
  final VoidCallback onVerLogs;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.security, size: 72, color: cs.primary),
            const SizedBox(height: 20),
            Text(
              'PIN de Administrador',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ingresa tu PIN de seguridad (6 dígitos)',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 16),
            _construirCampoPin(),
            const SizedBox(height: 24),
            _construirBotonIngresar(),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onVerLogs,
              icon: const Icon(Icons.bug_report_outlined, size: 16),
              label: const Text('Ver logs de diagnóstico'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirCampoPin() {
    return TextField(
      controller: pinController,
      obscureText: true,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        labelText: 'PIN de Administrador',
        prefixIcon: Icon(Icons.lock),
      ),
      onSubmitted: (_) => onIngresar(),
    );
  }

  Widget _construirBotonIngresar() {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onPressed: validando ? null : onIngresar,
      icon: validando
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.login),
      label: Text(validando ? 'Validando...' : 'Ingresar'),
    );
  }
}
