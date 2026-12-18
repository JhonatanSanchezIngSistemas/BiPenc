import 'package:flutter/material.dart';

class CamposFormularioProducto {
  CamposFormularioProducto._();

  static Widget campo(
    BuildContext context,
    TextEditingController ctrl,
    String label,
    IconData icon, {
    String? hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
  }) {
    final cs = Theme.of(context).colorScheme;
    return TextFormField(
      controller: ctrl,
      validator: validator,
      keyboardType: keyboardType,
      style: TextStyle(color: cs.onSurface),
      decoration: _inputDeco(context, label, icon, hint: hint),
    );
  }

  static Widget campoPrecio(
    BuildContext context,
    TextEditingController ctrl,
    String label, {
    String? Function(String?)? validator,
  }) {
    final cs = Theme.of(context).colorScheme;
    return TextFormField(
      controller: ctrl,
      validator: validator,
      style: TextStyle(color: cs.onSurface),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _inputDeco(context, label, Icons.attach_money).copyWith(
        prefixText: 'S/. ',
        prefixStyle: TextStyle(
            color: cs.primary, fontWeight: FontWeight.bold),
      ),
    );
  }

  static Widget campoNumero(
    BuildContext context,
    TextEditingController ctrl,
    String label,
  ) {
    final cs = Theme.of(context).colorScheme;
    return TextFormField(
      controller: ctrl,
      style: TextStyle(color: cs.onSurface),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _inputDeco(context, label, Icons.functions_outlined),
    );
  }

  static InputDecoration decoracion(
    BuildContext context,
    String label,
    IconData icon, {
    String? hint,
  }) {
    return _inputDeco(context, label, icon, hint: hint);
  }

  static InputDecoration _inputDeco(
    BuildContext context,
    String label,
    IconData icon, {
    String? hint,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: cs.onSurfaceVariant),
      hintStyle: TextStyle(color: cs.onSurfaceVariant.withValues(alpha: 0.7)),
      prefixIcon: Icon(icon, color: cs.primary),
      filled: true,
      fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.4),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.outline),
      ),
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
    );
  }
}
