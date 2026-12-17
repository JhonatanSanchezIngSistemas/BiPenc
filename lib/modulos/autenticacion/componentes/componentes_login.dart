import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Cabecera de marca de tienda para la pantalla de inicio de sesión.
class CabeceraMarcaLogin extends StatelessWidget {
  const CabeceraMarcaLogin({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: TokensColor.superficie,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: TokensColor.borde),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/logo/logo.png', fit: BoxFit.contain),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BiPenc POS',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: TokensColor.primario,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Exclusividades Jean Claudio',
                style: TextStyle(
                  fontSize: 12,
                  color: TokensColor.textoSecundario,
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: TokensColor.errorContenedor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline,
              size: 18,
              color: TokensColor.errorTexto,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mensaje,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: TokensColor.errorTexto,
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: TokensColor.doradoContenedor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'Primer ingreso: cambia la contraseña temporal para activar tu sesión.',
        style: TextStyle(
          fontSize: 12,
          color: TokensColor.doradoTexto,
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
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: cargando ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: TokensColor.superficie,
          foregroundColor: TokensColor.primario,
          side: const BorderSide(color: TokensColor.borde),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: cargando
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: TokensColor.primario,
                ),
              )
            : const Icon(Icons.fingerprint, size: 20, color: TokensColor.primario),
        label: const Text(
          'Ingresar con biometría',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: TokensColor.primario,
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
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.lock_outline,
          size: 14,
          color: TokensColor.textoSecundario,
        ),
        SizedBox(width: 6),
        Text(
          'Acceso seguro · OmniRetail Suite',
          style: TextStyle(
            fontSize: 12,
            color: TokensColor.textoSecundario,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
          style: const TextStyle(
            color: TokensColor.textoPrimario,
            letterSpacing: 8,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
          onChanged: onPinChanged,
          decoration: InputDecoration(
            hintText: '• • • • • •',
            hintStyle: const TextStyle(
              color: TokensColor.textoMuted,
              letterSpacing: 4,
            ),
            counterText: '',
            filled: true,
            fillColor: TokensColor.superficie,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: TokensColor.borde),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: TokensColor.bordeFoco),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: isAuthenticating ? null : onDesbloquear,
            style: FilledButton.styleFrom(
              backgroundColor: TokensColor.primario,
              foregroundColor: TokensColor.superficie,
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
          activeThumbColor: TokensColor.primario,
          title: const Text(
            'Usar huella (opcional)',
            style: TextStyle(
              color: TokensColor.textoSecundario,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onCerrarSesion,
          child: const Text(
            'Cerrar Sesión',
            style: TextStyle(color: TokensColor.textoMuted),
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
            color: lleno ? TokensColor.primario : Colors.transparent,
            border: Border.all(
              color: lleno ? TokensColor.primario : TokensColor.borde,
              width: 1.5,
            ),
          ),
        );
      }),
    );
  }
}
