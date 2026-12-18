import 'package:flutter/material.dart';
import 'campos_formulario_producto.dart';

/// Sección de almacén, ubicación física y stock inicial del formulario de producto.
class SeccionAlmacenStock extends StatelessWidget {
  final TextEditingController stockCtrl;
  final TextEditingController pisoCtrl;
  final TextEditingController cajaCtrl;
  final TextEditingController campanaCtrl;

  const SeccionAlmacenStock({
    super.key,
    required this.stockCtrl,
    required this.pisoCtrl,
    required this.cajaCtrl,
    required this.campanaCtrl,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: cs.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Almacén, Caja y Conteo Físico',
                style: TextStyle(
                  color: cs.onSurface,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CamposFormularioProducto.campoNumero(
                  context,
                  stockCtrl,
                  'Stock Inicial (Unids)',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CamposFormularioProducto.campo(
                  context,
                  pisoCtrl,
                  'Piso / Almacén',
                  Icons.layers_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CamposFormularioProducto.campo(
                  context,
                  cajaCtrl,
                  'Caja / Contenedor',
                  Icons.all_inbox_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CamposFormularioProducto.campo(
                  context,
                  campanaCtrl,
                  'Campaña / Temporada',
                  Icons.event_note_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Banner rápido para guardar borrador con foto y continuar capturando el siguiente.
class BannerBorradorRapidoFoto extends StatelessWidget {
  final VoidCallback onGuardarYSiguiente;

  const BannerBorradorRapidoFoto({
    super.key,
    required this.onGuardarYSiguiente,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.secondary.withValues(alpha: 0.5), width: 0.8),
      ),
      child: Row(
        children: [
          Icon(Icons.flash_on, color: cs.secondary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Foto lista. Puedes guardar borrador y nombrar o poner precios después.',
              style: TextStyle(color: cs.onSecondaryContainer, fontSize: 11),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.secondary,
              foregroundColor: cs.onSecondary,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onPressed: onGuardarYSiguiente,
            child: const Text(
              'Guardar y Siguiente',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}
