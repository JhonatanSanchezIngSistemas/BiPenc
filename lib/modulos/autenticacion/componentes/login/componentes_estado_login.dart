import 'package:flutter/material.dart';

import '../componentes_login.dart';

/// Cabecera de estado y subtítulo contextual del inicio de sesión.
class CabeceraEstadoLogin extends StatelessWidget {
  /// Crea la cabecera contextual según exista una sesión activa.
  const CabeceraEstadoLogin({required this.hasSession, super.key});

  /// Indica si el terminal ya tiene una sesión autenticada bloqueada.
  final bool hasSession;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CabeceraMarcaLogin(),
        const SizedBox(height: 28),
        Text(
          hasSession ? 'Sesión activa' : 'Inicia sesión',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: cs.primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          hasSession
              ? 'Desbloquea tu terminal para continuar operando.'
              : 'Accede a la operación de tu tienda.',
          style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Panel de desbloqueo de sesión activa con banner opcional de error.
class PanelSesionActivaLogin extends StatelessWidget {
  /// Crea el panel de desbloqueo para sesión ya iniciada.
  const PanelSesionActivaLogin({
    required this.pinController,
    required this.isAuthenticating,
    required this.huellaHabilitada,
    required this.onPinChanged,
    required this.onDesbloquear,
    required this.onBiometria,
    required this.onToggleHuella,
    required this.onCerrarSesion,
    this.errorMensaje,
    super.key,
  });

  /// Controlador del campo PIN de 6 dígitos.
  final TextEditingController pinController;

  /// Indica si hay una verificación en curso.
  final bool isAuthenticating;

  /// Indica si la huella opcional está activada.
  final bool huellaHabilitada;

  /// Mensaje de error opcional a mostrar sobre el panel.
  final String? errorMensaje;

  /// Callback al cambiar el valor del PIN.
  final ValueChanged<String> onPinChanged;

  /// Callback al solicitar desbloqueo con PIN.
  final VoidCallback onDesbloquear;

  /// Callback al solicitar desbloqueo biométrico.
  final VoidCallback onBiometria;

  /// Callback al activar o desactivar huella opcional.
  final ValueChanged<bool> onToggleHuella;

  /// Callback al cerrar la sesión activa.
  final VoidCallback onCerrarSesion;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (errorMensaje != null) ...[
          BannerErrorLogin(mensaje: errorMensaje!),
          const SizedBox(height: 16),
        ],
        PanelDesbloqueoSesion(
          pinController: pinController,
          isAuthenticating: isAuthenticating,
          huellaHabilitada: huellaHabilitada,
          onPinChanged: onPinChanged,
          onDesbloquear: onDesbloquear,
          onBiometria: onBiometria,
          onToggleHuella: onToggleHuella,
          onCerrarSesion: onCerrarSesion,
        ),
      ],
    );
  }
}

/// Pie de pantalla con sello de acceso seguro y versión instalada.
class PieVersionLogin extends StatelessWidget {
  /// Crea el pie de pantalla con versión opcional de la aplicación.
  const PieVersionLogin({this.version, super.key});

  /// Versión de la aplicación sin prefijo `v`, o `null` si no está disponible.
  final String? version;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sufijo = version != null ? ' · v$version' : '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PieAccesoSeguroLogin(),
        if (sufijo.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'BiPenc POS$sufijo',
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

/// Contenedor responsivo centrado con desplazamiento para las vistas de login.
class ContenedorLayoutLogin extends StatelessWidget {
  /// Crea el contenedor principal del flujo de autenticación.
  const ContenedorLayoutLogin({
    required this.child,
    this.version,
    super.key,
  });

  /// Contenido principal a renderizar sobre el pie de página.
  final Widget child;

  /// Versión opcional de la aplicación para mostrar en el pie.
  final String? version;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(24),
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
                    child,
                    const SizedBox(height: 24),
                    PieVersionLogin(version: version),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
