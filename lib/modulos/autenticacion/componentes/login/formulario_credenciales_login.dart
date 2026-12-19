import 'package:flutter/material.dart';

import '../componentes_login.dart';

/// Valida que el identificador ingresado sea un DNI de 8 dígitos o alias válido.
String? validarDniOUsuarioLogin(String? valor) {
  final val = (valor ?? '').trim();
  if (val.isEmpty) return 'Ingresa tu DNI o usuario';
  if (RegExp(r'^\d+$').hasMatch(val) && val.length != 8) {
    return 'El DNI debe tener exactamente 8 dígitos';
  }
  if (val.length < 4 || val.contains(' ')) {
    return 'Usuario inválido (sin espacios, mín. 4 caracteres)';
  }
  return null;
}

/// Formulario de credenciales (DNI o usuario y contraseña) para iniciar sesión.
class FormularioCredencialesLogin extends StatelessWidget {
  /// Crea el formulario de credenciales del login.
  const FormularioCredencialesLogin({
    required this.formKey,
    required this.emailCtrl,
    required this.passCtrl,
    required this.pinFocusNode,
    required this.showPass,
    required this.isProcessingForm,
    required this.huellaHabilitada,
    required this.isAuthenticating,
    required this.onTogglePass,
    required this.onSubmit,
    required this.onBiometria,
    this.errorMensaje,
    super.key,
  });

  /// Llave de validación del formulario.
  final GlobalKey<FormState> formKey;

  /// Controlador del campo DNI o usuario.
  final TextEditingController emailCtrl;

  /// Controlador del campo de contraseña.
  final TextEditingController passCtrl;

  /// Nodo de foco para el campo de contraseña.
  final FocusNode pinFocusNode;

  /// Indica si la contraseña se muestra en texto plano.
  final bool showPass;

  /// Indica si el envío del formulario está en proceso.
  final bool isProcessingForm;

  /// Mensaje de error opcional devuelto por la autenticación.
  final String? errorMensaje;

  /// Indica si el acceso biométrico opcional está habilitado.
  final bool huellaHabilitada;

  /// Indica si hay una verificación biométrica en curso.
  final bool isAuthenticating;

  /// Alterna la visibilidad de la contraseña.
  final VoidCallback onTogglePass;

  /// Envía las credenciales del formulario.
  final VoidCallback onSubmit;

  /// Dispara la autenticación biométrica.
  final VoidCallback onBiometria;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _construirCampoDni(cs),
          const SizedBox(height: 16),
          _construirCampoPassword(cs),
          if (errorMensaje != null) ...[
            const SizedBox(height: 16),
            BannerErrorLogin(mensaje: errorMensaje!),
          ],
          const SizedBox(height: 20),
          _construirBotonIniciarSesion(cs),
          const SizedBox(height: 16),
          const NotaPrimerIngresoLogin(),
          if (huellaHabilitada) ...[
            const SizedBox(height: 12),
            BotonBiometriaLogin(
              onPressed: onBiometria,
              cargando: isAuthenticating,
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirCampoDni(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _etiquetaCampo('DNI (8 dígitos)', cs),
        const SizedBox(height: 6),
        TextFormField(
          controller: emailCtrl,
          keyboardType: TextInputType.text,
          style: TextStyle(color: cs.onSurface, fontSize: 14),
          validator: validarDniOUsuarioLogin,
          decoration: _decoracionInput(cs: cs, hint: 'Ingresa tu DNI o usuario'),
        ),
      ],
    );
  }

  Widget _construirCampoPassword(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _etiquetaCampo('Contraseña', cs),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: passCtrl,
                obscureText: !showPass,
                keyboardType: TextInputType.visiblePassword,
                focusNode: pinFocusNode,
                style: TextStyle(color: cs.onSurface, fontSize: 14),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Ingresa tu contraseña' : null,
                decoration: _decoracionInput(cs: cs, hint: '••••••••'),
              ),
            ),
            const SizedBox(width: 8),
            _construirBotonVisibilidadPassword(cs),
          ],
        ),
      ],
    );
  }

  Widget _etiquetaCampo(String texto, ColorScheme cs) {
    return Text(
      texto,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: cs.onSurfaceVariant,
      ),
    );
  }

  Widget _construirBotonVisibilidadPassword(ColorScheme cs) {
    return SizedBox(
      width: 48,
      height: 48,
      child: Material(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTogglePass,
          child: Icon(
            showPass
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 20,
            color: cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  InputDecoration _decoracionInput({
    required ColorScheme cs,
    required String hint,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
      filled: true,
      fillColor: cs.surface,
      constraints: const BoxConstraints(minHeight: 48),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: _bordeInput(cs.outline),
      focusedBorder: _bordeInput(cs.primary, ancho: 1.5),
      errorBorder: _bordeInput(cs.error),
      focusedErrorBorder: _bordeInput(cs.error, ancho: 1.5),
    );
  }

  OutlineInputBorder _bordeInput(Color color, {double ancho = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: ancho),
    );
  }

  Widget _construirBotonIniciarSesion(ColorScheme cs) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: isProcessingForm ? null : onSubmit,
        style: FilledButton.styleFrom(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: isProcessingForm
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
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
      ),
    );
  }
}
