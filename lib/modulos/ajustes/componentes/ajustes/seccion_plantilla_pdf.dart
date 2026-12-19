import 'package:bipenc/modulos/ajustes/componentes/ajustes/controladores_ajustes.dart';
import 'package:flutter/material.dart';

/// Tarjeta con la configuración de la plantilla PDF A4, API DNI y vista previa.
class SeccionPlantillaPdf extends StatelessWidget {
  /// Crea la sección de plantilla PDF y prueba de API DNI.
  const SeccionPlantillaPdf({
    super.key,
    required this.controladores,
    required this.previsualizando,
    required this.onToggleQr,
    required this.onCargarLogo,
    required this.onProbarDni,
    required this.onPrevisualizarPdf,
  });

  /// Controladores y banderas del formulario de ajustes.
  final ControladoresAjustes controladores;

  /// Indica si se está generando el PDF de previsualización.
  final bool previsualizando;

  /// Actualiza si el comprobante PDF incluye código QR.
  final ValueChanged<bool> onToggleQr;

  /// Callback para seleccionar una imagen local como logo PDF.
  final VoidCallback onCargarLogo;

  /// Callback para probar la consulta al endpoint de DNI.
  final VoidCallback onProbarDni;

  /// Callback para generar y compartir el PDF demo.
  final VoidCallback onPrevisualizarPdf;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Plantilla PDF A4 (doble columna)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),
            const SizedBox(height: 12),
            _construirCamposPdf(),
            const SizedBox(height: 12),
            _construirSwitchQr(),
            const SizedBox(height: 12),
            _construirSelectorLogo(cs),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),
            ..._construirSeccionDni(cs),
            const SizedBox(height: 12),
            _construirBotonPreview(cs),
          ],
        ),
      ),
    );
  }

  Widget _construirCamposPdf() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _campoWrap(controladores.pdfNombre, 'Nombre empresa (PDF)', 340),
        _campoWrap(controladores.pdfRuc, 'RUC (PDF)', 200),
        _campoWrap(controladores.pdfTel, 'Teléfono / WhatsApp (PDF)', 220),
        _campoWrap(controladores.pdfDir, 'Dirección (PDF)', 360),
        _campoWrap(controladores.pdfTagline, 'Frase calidad/servicio', 340),
        _campoWrap(controladores.pdfFooter, 'Footer (PDF)', 340),
        _campoWrap(controladores.pdfAutor, 'Autor/Firma (PDF)', 340),
      ],
    );
  }

  Widget _campoWrap(TextEditingController ctrl, String label, double width) {
    return SizedBox(
      width: width,
      child: TextFormField(
        controller: ctrl,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _construirSwitchQr() {
    return SwitchListTile.adaptive(
      value: controladores.pdfShowQr,
      onChanged: onToggleQr,
      contentPadding: EdgeInsets.zero,
      title: const Text('Incluir QR de comprobante en PDF'),
      subtitle: const Text(
        'Usa los datos SUNAT (serie, correlativo, total, IGV) para evitar reimpresiones incorrectas.',
      ),
    );
  }

  Widget _construirSelectorLogo(ColorScheme cs) {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: controladores.pdfLogoPath,
            decoration: const InputDecoration(
              labelText: 'Ruta logo local (PDF, opcional)',
              border: OutlineInputBorder(),
            ),
            readOnly: true,
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: onCargarLogo,
          icon: const Icon(Icons.upload),
          label: const Text('Cargar logo'),
          style: OutlinedButton.styleFrom(
            foregroundColor: cs.primary,
            side: BorderSide(color: cs.primary),
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _construirSeccionDni(ColorScheme cs) {
    return [
      const Text(
        'API DNI (opcional)',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
      const SizedBox(height: 10),
      TextFormField(
        controller: controladores.dniUrl,
        decoration: const InputDecoration(
          labelText: 'Endpoint API DNI',
          border: OutlineInputBorder(),
          helperText: 'Ej: https://api.midni.pe/dni',
        ),
      ),
      const SizedBox(height: 10),
      TextFormField(
        controller: controladores.dniToken,
        decoration: const InputDecoration(
          labelText: 'Token Bearer',
          border: OutlineInputBorder(),
          helperText: 'Se guarda localmente (SharedPreferences)',
        ),
        obscureText: true,
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: onProbarDni,
        icon: const Icon(Icons.search),
        label: const Text('Probar consulta DNI (12345678)'),
        style: OutlinedButton.styleFrom(
          foregroundColor: cs.primary,
          side: BorderSide(color: cs.primary),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    ];
  }

  Widget _construirBotonPreview(ColorScheme cs) {
    return FilledButton.icon(
      onPressed: previsualizando ? null : onPrevisualizarPdf,
      icon: const Icon(Icons.picture_as_pdf),
      label: Text(previsualizando ? 'Generando...' : 'Previsualizar PDF'),
      style: FilledButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
