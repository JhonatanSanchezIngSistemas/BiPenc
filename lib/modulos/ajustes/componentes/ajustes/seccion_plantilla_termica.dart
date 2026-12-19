import 'package:bipenc/modulos/ajustes/componentes/ajustes/controladores_ajustes.dart';
import 'package:flutter/material.dart';

/// Tarjeta con la configuración específica de la plantilla térmica (ticket).
class SeccionPlantillaTermica extends StatelessWidget {
  /// Crea la sección de plantilla térmica.
  const SeccionPlantillaTermica({super.key, required this.controladores});

  /// Controladores del formulario de ajustes.
  final ControladoresAjustes controladores;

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
          children: [
            const Text(
              'Plantilla Térmica (Ticket)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),
            const SizedBox(height: 12),
            _campo(controladores.thermalNombre, 'Nombre (térmica)'),
            const SizedBox(height: 12),
            _campo(controladores.thermalRuc, 'RUC (térmica)'),
            const SizedBox(height: 12),
            _campo(controladores.thermalTel, 'Teléfono (térmica)'),
            const SizedBox(height: 12),
            _campo(controladores.thermalDir, 'Dirección (térmica)'),
            const SizedBox(height: 12),
            _campo(controladores.thermalMsg, 'Mensaje final (térmica)'),
          ],
        ),
      ),
    );
  }

  Widget _campo(TextEditingController controller, String label) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }
}
