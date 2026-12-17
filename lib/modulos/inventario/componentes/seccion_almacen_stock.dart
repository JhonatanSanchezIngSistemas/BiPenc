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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.inventory_2_outlined,
                  color: Colors.tealAccent, size: 20),
              SizedBox(width: 8),
              Text(
                'Almacén, Caja y Conteo Físico',
                style: TextStyle(
                  color: Colors.white,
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
                  stockCtrl,
                  'Stock Inicial (Unids)',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CamposFormularioProducto.campo(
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
                  cajaCtrl,
                  'Caja / Contenedor',
                  Icons.all_inbox_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CamposFormularioProducto.campo(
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
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade900.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.amber.shade700, width: 0.8),
      ),
      child: Row(
        children: [
          const Icon(Icons.flash_on, color: Colors.amberAccent, size: 20),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Foto lista. Puedes guardar borrador y nombrar o poner precios después.',
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.amber.shade700,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
