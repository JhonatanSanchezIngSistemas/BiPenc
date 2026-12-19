import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'estilos_crear_pedido.dart';

/// Sección de fecha y hora de recojo del formulario de creación de pedido.
class SeccionRecojoPedido extends StatelessWidget {
  /// Fecha de recojo seleccionada actualmente.
  final DateTime fechaRecojo;

  /// Hora de recojo seleccionada actualmente.
  final TimeOfDay horaRecojo;

  /// Controlador del campo editable de hora (`HH:mm`).
  final TextEditingController horaCtrl;

  /// Callback invocado al elegir una nueva fecha.
  final ValueChanged<DateTime> onFechaChanged;

  /// Callback invocado al elegir o escribir una nueva hora válida.
  final ValueChanged<TimeOfDay> onHoraChanged;

  /// Crea la sección de selección de fecha y hora de recojo.
  const SeccionRecojoPedido({
    super.key,
    required this.fechaRecojo,
    required this.horaRecojo,
    required this.horaCtrl,
    required this.onFechaChanged,
    required this.onHoraChanged,
  });

  Future<void> _elegirFecha(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: fechaRecojo,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      onFechaChanged(picked);
    }
  }

  Future<void> _elegirHora(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final picked = await showTimePicker(
      context: context,
      initialTime: horaRecojo,
    );
    if (picked != null && context.mounted) {
      horaCtrl.text = picked.format(context);
      onHoraChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => _elegirFecha(context),
          child: InputDecorator(
            decoration: EstilosCrearPedido.campoDecoracion(
              context,
              'Fecha de Recojo',
              Icons.calendar_today,
            ),
            child: Text(
              DateFormat('dd/MM/yyyy').format(fechaRecojo),
              style: TextStyle(color: scheme.onSurface, fontSize: 16),
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: horaCtrl,
          style: TextStyle(color: scheme.onSurface),
          keyboardType: TextInputType.number,
          decoration: EstilosCrearPedido.campoDecoracion(
            context,
            'Hora de Recojo (HH:mm)',
            Icons.schedule,
            suffixIcon: IconButton(
              icon: Icon(Icons.access_time, color: scheme.onSurfaceVariant),
              onPressed: () => _elegirHora(context),
            ),
          ),
          onChanged: (valor) {
            final parsed = EstilosCrearPedido.parsearHoraTexto(valor);
            if (parsed != null) onHoraChanged(parsed);
          },
        ),
      ],
    );
  }
}
