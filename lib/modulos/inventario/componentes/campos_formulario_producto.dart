import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

class CamposFormularioProducto {
  CamposFormularioProducto._();

  static Widget campo(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    String? hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: ctrl,
      validator: validator,
      keyboardType: keyboardType,
      style: const TextStyle(color: TokensColor.textoPrimario),
      decoration: _inputDeco(label, icon, hint: hint),
    );
  }

  static Widget campoPrecio(
    TextEditingController ctrl,
    String label, {
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      validator: validator,
      style: const TextStyle(color: TokensColor.textoPrimario),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _inputDeco(label, Icons.attach_money).copyWith(
        prefixText: 'S/. ',
        prefixStyle: const TextStyle(
            color: TokensColor.primario, fontWeight: FontWeight.bold),
      ),
    );
  }

  static Widget campoNumero(TextEditingController ctrl, String label) {
    return TextFormField(
      controller: ctrl,
      style: const TextStyle(color: TokensColor.textoPrimario),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _inputDeco(label, Icons.functions_outlined),
    );
  }

  static InputDecoration decoracion(String label, IconData icon, {String? hint}) {
    return _inputDeco(label, icon, hint: hint);
  }

  static InputDecoration _inputDeco(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: TokensColor.textoSecundario),
      hintStyle: const TextStyle(color: TokensColor.textoMuted),
      prefixIcon: Icon(icon, color: TokensColor.primario),
      filled: true,
      fillColor: TokensColor.superficieElevada,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: TokensColor.borde),
      ),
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
    );
  }
}
