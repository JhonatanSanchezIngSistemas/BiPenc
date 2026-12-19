import 'package:bipenc/modulos/ajustes/componentes/ajustes/controladores_ajustes.dart';
import 'package:flutter/material.dart';

/// Tarjeta con los datos principales de la empresa para impresión.
class SeccionDatosEmpresa extends StatelessWidget {
  /// Crea la sección de datos generales de la empresa.
  const SeccionDatosEmpresa({super.key, required this.controladores});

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
              'Datos de la Empresa para Impresión',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),
            const SizedBox(height: 12),
            TextFormField(
              controller: controladores.nombre,
              decoration: const InputDecoration(
                labelText: 'Nombre Comercial (Ej. Doña Lola)',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v!.isEmpty ? 'Requerido' : null,
            ),
            const SizedBox(height: 16),
            _campo(controladores.ruc, 'RUC / NIT'),
            const SizedBox(height: 16),
            _campo(controladores.tel, 'Teléfono / WhatsApp'),
            const SizedBox(height: 16),
            _campo(controladores.dir, 'Dirección'),
            const SizedBox(height: 16),
            _campo(controladores.msg, 'Mensaje de Despedida'),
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
