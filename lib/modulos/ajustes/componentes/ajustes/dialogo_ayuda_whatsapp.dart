import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

/// Muestra el diálogo informativo para configurar WhatsApp Business API.
void mostrarDialogoAyudaWhatsApp(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) => const _DialogoAyudaWhatsApp(),
  );
}

class _DialogoAyudaWhatsApp extends StatelessWidget {
  const _DialogoAyudaWhatsApp();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Row(
        children: [
          const Icon(Icons.chat_bubble_outline, color: TokensColor.exito),
          const SizedBox(width: 8),
          Text('WhatsApp (Meta)', style: TextStyle(color: cs.onSurface)),
        ],
      ),
      content: _construirContenido(cs),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('CERRAR'),
        ),
      ],
    );
  }

  Widget _construirContenido(ColorScheme cs) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Para integrar WhatsApp Business API (Cloud), debes registrar la app en el portal de Meta Developers.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 12),
        _etiquetaSeccion('Package Name:', cs),
        Text('com.jhonatan.bipenc', style: TextStyle(color: cs.onSurface)),
        const SizedBox(height: 12),
        _etiquetaSeccion('SHA-256 Check (Terminal):', cs),
        Text(
          'keytool -list -v -keystore ~/.android/debug.keystore',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
        ),
        const SizedBox(height: 12),
        Text(
          'Cierra el reporte de cierre Z y compártelo usando el botón de compartir.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
        ),
      ],
    );
  }

  Widget _etiquetaSeccion(String texto, ColorScheme cs) {
    return Text(
      texto,
      style: TextStyle(
        color: cs.primary,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
    );
  }
}
