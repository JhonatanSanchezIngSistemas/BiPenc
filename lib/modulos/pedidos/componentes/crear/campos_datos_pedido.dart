import 'package:flutter/material.dart';

import 'estilos_crear_pedido.dart';
import 'selector_responsables_pedido.dart';

/// Campos principales del cliente, montos, bultos y notas para crear un pedido.
class CamposDatosPedido extends StatelessWidget {
  /// Controlador del nombre del cliente.
  final TextEditingController clienteCtrl;

  /// Controlador del teléfono opcional.
  final TextEditingController telefonoCtrl;

  /// Controlador del monto total de la lista.
  final TextEditingController totalCtrl;

  /// Controlador del monto adelantado o pagado.
  final TextEditingController pagadoCtrl;

  /// Controlador de cantidad opcional de bultos.
  final TextEditingController bultosCtrl;

  /// Controlador de notas adicionales.
  final TextEditingController notasCtrl;

  /// Destinatario seleccionado (`NIÑO`, `NIÑA` o `null`).
  final String? destinatario;

  /// Callback al cambiar el destinatario.
  final ValueChanged<String?> onDestinatarioChanged;

  /// Lista de responsables disponibles.
  final List<String> responsablesDisponibles;

  /// Conjunto de responsables seleccionados.
  final Set<String> responsablesSeleccionados;

  /// Callback al actualizar los responsables asignados.
  final ValueChanged<Set<String>> onResponsablesChanged;

  /// Crea el grupo de campos principales para el formulario de creación.
  const CamposDatosPedido({
    super.key,
    required this.clienteCtrl,
    required this.telefonoCtrl,
    required this.totalCtrl,
    required this.pagadoCtrl,
    required this.bultosCtrl,
    required this.notasCtrl,
    required this.destinatario,
    required this.onDestinatarioChanged,
    required this.responsablesDisponibles,
    required this.responsablesSeleccionados,
    required this.onResponsablesChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: clienteCtrl,
          style: TextStyle(color: scheme.onSurface),
          decoration: EstilosCrearPedido.campoDecoracion(
            context,
            'Nombre del Cliente',
            Icons.person,
          ),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: destinatario,
          decoration: EstilosCrearPedido.campoDecoracion(
            context,
            'Destinatario',
            Icons.child_friendly,
          ),
          dropdownColor: scheme.surface,
          style: TextStyle(color: scheme.onSurface),
          items: const [
            DropdownMenuItem(value: 'NIÑO', child: Text('Niño')),
            DropdownMenuItem(value: 'NIÑA', child: Text('Niña')),
          ],
          onChanged: onDestinatarioChanged,
        ),
        const SizedBox(height: 16),
        SelectorResponsablesPedido(
          disponibles: responsablesDisponibles,
          seleccionados: responsablesSeleccionados,
          onChanged: onResponsablesChanged,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: telefonoCtrl,
          style: TextStyle(color: scheme.onSurface),
          keyboardType: TextInputType.phone,
          decoration: EstilosCrearPedido.campoDecoracion(
            context,
            'Teléfono (opcional)',
            Icons.phone,
          ),
        ),
        const SizedBox(height: 16),
        _FilaMontosPedido(totalCtrl: totalCtrl, pagadoCtrl: pagadoCtrl),
        const SizedBox(height: 12),
        TextField(
          controller: bultosCtrl,
          style: TextStyle(color: scheme.onSurface),
          keyboardType: TextInputType.number,
          decoration: EstilosCrearPedido.campoDecoracion(
            context,
            'Bultos (opcional)',
            Icons.inventory_2_outlined,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: notasCtrl,
          style: TextStyle(color: scheme.onSurface),
          maxLines: 2,
          decoration: EstilosCrearPedido.campoDecoracion(
            context,
            'Notas',
            Icons.note_alt_outlined,
          ),
        ),
      ],
    );
  }
}

class _FilaMontosPedido extends StatelessWidget {
  final TextEditingController totalCtrl;
  final TextEditingController pagadoCtrl;

  const _FilaMontosPedido({
    required this.totalCtrl,
    required this.pagadoCtrl,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: totalCtrl,
            style: TextStyle(color: scheme.onSurface),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: EstilosCrearPedido.campoDecoracion(
              context,
              'Total (S/.)',
              Icons.receipt_long,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: pagadoCtrl,
            style: TextStyle(color: scheme.onSurface),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: EstilosCrearPedido.campoDecoracion(
              context,
              'Pagado (S/.)',
              Icons.attach_money,
            ),
          ),
        ),
      ],
    );
  }
}
