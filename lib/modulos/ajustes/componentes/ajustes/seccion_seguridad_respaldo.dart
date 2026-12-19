import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

/// Sección con opciones de sincronización Wi-Fi, respaldo en frío
/// y ayuda de integración con WhatsApp Business API.
class SeccionSeguridadRespaldo extends StatelessWidget {
  /// Crea la sección de seguridad y respaldo.
  const SeccionSeguridadRespaldo({
    super.key,
    required this.soloWifi,
    required this.onToggleSoloWifi,
    required this.onGenerarBackup,
    required this.onMostrarAyudaWhatsApp,
  });

  /// Indica si las subidas de fotos y respaldos requieren Wi-Fi.
  final bool soloWifi;

  /// Callback ejecutado al alternar el uso exclusivo de Wi-Fi.
  final ValueChanged<bool> onToggleSoloWifi;

  /// Callback para generar la copia de seguridad local.
  final VoidCallback onGenerarBackup;

  /// Callback para abrir el diálogo de ayuda de WhatsApp.
  final VoidCallback onMostrarAyudaWhatsApp;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        const SizedBox(height: 16),
        const Text(
          'Seguridad y Respaldo',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text('Subir Fotos/Backups Solo con Wi-Fi'),
          subtitle: const Text(
            'Evita consumir el plan de datos móviles del dispositivo.',
          ),
          value: soloWifi,
          activeThumbColor: cs.primary,
          onChanged: onToggleSoloWifi,
        ),
        const SizedBox(height: 12),
        _construirBotonBackup(cs),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: onMostrarAyudaWhatsApp,
          icon: const Icon(
            Icons.chat_bubble_outline,
            color: TokensColor.exito,
          ),
          label: const Text(
            'Configuración WhatsApp (Meta/SHA-256)',
            style: TextStyle(color: TokensColor.exito),
          ),
        ),
      ],
    );
  }

  Widget _construirBotonBackup(ColorScheme cs) {
    return OutlinedButton.icon(
      onPressed: onGenerarBackup,
      icon: const Icon(Icons.backup),
      label: const Text(
        'Generar Copia de Seguridad (Respaldo en Frío)',
        style: TextStyle(fontSize: 15),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.primary,
        side: BorderSide(color: cs.primary),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
