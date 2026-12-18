import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Cabecera de marca de tienda para la pantalla de inicio de sesión.
class CabeceraMarcaLogin extends StatelessWidget {
  const CabeceraMarcaLogin({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.outline),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/logo/logo.png', fit: BoxFit.contain),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BiPenc POS',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Exclusividades Jean Claudio',
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Banner inline para mostrar errores de autenticación.
class BannerErrorLogin extends StatelessWidget {
  const BannerErrorLogin({required this.mensaje, super.key});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline,
              size: 18,
              color: cs.onErrorContainer,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mensaje,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: cs.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nota informativa para cuentas de primer ingreso.
class NotaPrimerIngresoLogin extends StatelessWidget {
  const NotaPrimerIngresoLogin({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Primer ingreso: cambia la contraseña temporal para activar tu sesión.',
        style: TextStyle(
          fontSize: 12,
          color: cs.onSecondaryContainer,
        ),
      ),
    );
  }
}

/// Botón secundario de ancho completo para autenticación biométrica.
class BotonBiometriaLogin extends StatelessWidget {
  const BotonBiometriaLogin({
    required this.onPressed,
    this.cargando = false,
    super.key,
  });

  final VoidCallback? onPressed;
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: cargando ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: cs.surface,
          foregroundColor: cs.primary,
          side: BorderSide(color: cs.outline),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: cargando
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: cs.primary,
                ),
              )
            : Icon(Icons.fingerprint, size: 20, color: cs.primary),
        label: Text(
          'Ingresar con biometría',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: cs.primary,
          ),
        ),
      ),
    );
  }
}

/// Pie de página institucional con ícono de seguridad.
class PieAccesoSeguroLogin extends StatelessWidget {
  const PieAccesoSeguroLogin({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.lock_outline,
          size: 14,
          color: cs.onSurfaceVariant,
        ),
        const SizedBox(width: 6),
        Text(
          'Acceso seguro · OmniRetail Suite',
          style: TextStyle(
            fontSize: 12,
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Panel de desbloqueo por PIN de 6 dígitos o biometría cuando existe sesión activa.
class PanelDesbloqueoSesion extends StatelessWidget {
  const PanelDesbloqueoSesion({
    required this.pinController,
    required this.isAuthenticating,
    required this.huellaHabilitada,
    required this.onPinChanged,
    required this.onDesbloquear,
    required this.onBiometria,
    required this.onToggleHuella,
    required this.onCerrarSesion,
    super.key,
  });

  final TextEditingController pinController;
  final bool isAuthenticating;
  final bool huellaHabilitada;
  final ValueChanged<String> onPinChanged;
  final VoidCallback onDesbloquear;
  final VoidCallback onBiometria;
  final ValueChanged<bool> onToggleHuella;
  final VoidCallback onCerrarSesion;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ingresa tu PIN de 6 dígitos',
          style: TextStyle(
            color: cs.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 12),
        _IndicadoresPin6(longitud: pinController.text.length),
        const SizedBox(height: 12),
        TextField(
          controller: pinController,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          style: TextStyle(
            color: cs.onSurface,
            letterSpacing: 8,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
          onChanged: onPinChanged,
          decoration: InputDecoration(
            hintText: '• • • • • •',
            hintStyle: TextStyle(
              color: cs.onSurfaceVariant,
              letterSpacing: 4,
            ),
            counterText: '',
            filled: true,
            fillColor: cs.surface,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.outline),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: cs.primary),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: isAuthenticating ? null : onDesbloquear,
            style: FilledButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Desbloquear',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 12),
        BotonBiometriaLogin(
          onPressed: onBiometria,
          cargando: isAuthenticating,
        ),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          value: huellaHabilitada,
          onChanged: isAuthenticating ? null : onToggleHuella,
          dense: true,
          contentPadding: EdgeInsets.zero,
          activeThumbColor: cs.primary,
          title: Text(
            'Usar huella (opcional)',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onCerrarSesion,
          child: Text(
            'Cerrar Sesión',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class _IndicadoresPin6 extends StatelessWidget {
  const _IndicadoresPin6({required this.longitud});

  final int longitud;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(6, (i) {
        final lleno = i < longitud;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: lleno ? cs.primary : Colors.transparent,
            border: Border.all(
              color: lleno ? cs.primary : cs.outline,
              width: 1.5,
            ),
          ),
        );
      }),
    );
  }
}
