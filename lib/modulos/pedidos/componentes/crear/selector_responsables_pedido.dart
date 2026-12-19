import 'package:flutter/material.dart';

import 'estilos_crear_pedido.dart';

/// Selector visual de responsables con chips removibles y diálogo multi-selección.
class SelectorResponsablesPedido extends StatelessWidget {
  /// Lista completa de usuarios disponibles para asignar al pedido.
  final List<String> disponibles;

  /// Conjunto actual de responsables seleccionados.
  final Set<String> seleccionados;

  /// Callback invocado con la nueva selección de responsables.
  final ValueChanged<Set<String>> onChanged;

  /// Crea el selector de responsables para el formulario de pedido.
  const SelectorResponsablesPedido({
    super.key,
    required this.disponibles,
    required this.seleccionados,
    required this.onChanged,
  });

  Future<void> _abrirDialogo(BuildContext context) async {
    final resultado = await mostrarDialogoResponsablesPedido(
      context,
      disponibles: disponibles,
      seleccionados: seleccionados,
    );
    if (resultado != null) {
      onChanged(resultado);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecorator(
      decoration: EstilosCrearPedido.campoDecoracion(
        context,
        'Responsables',
        Icons.badge_outlined,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: seleccionados.isEmpty
                ? [
                    Text(
                      'Sin asignar',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ]
                : seleccionados
                    .map(
                      (r) => Chip(
                        label: Text(r),
                        onDeleted: () {
                          final copia = Set<String>.from(seleccionados)
                            ..remove(r);
                          onChanged(copia);
                        },
                      ),
                    )
                    .toList(),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _abrirDialogo(context),
            icon: const Icon(Icons.group_add_outlined),
            label: const Text('Asignar responsables'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
            ),
          ),
        ],
      ),
    );
  }
}

/// Abre un diálogo con casillas para seleccionar múltiples responsables.
///
/// Retorna el conjunto actualizado al confirmar o `null` si se cancela.
Future<Set<String>?> mostrarDialogoResponsablesPedido(
  BuildContext context, {
  required List<String> disponibles,
  required Set<String> seleccionados,
}) {
  final temp = Set<String>.from(seleccionados);
  return showDialog<Set<String>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setStateDialog) {
        final scheme = Theme.of(context).colorScheme;
        return AlertDialog(
          backgroundColor: scheme.surface,
          title: Text(
            'Asignar responsables',
            style: TextStyle(color: scheme.onSurface),
          ),
          content: SizedBox(
            width: 340,
            child: disponibles.isEmpty
                ? Text(
                    'No se encontraron usuarios registrados',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: disponibles
                        .map(
                          (u) => CheckboxListTile(
                            value: temp.contains(u),
                            onChanged: (v) => setStateDialog(() {
                              if (v == true) {
                                temp.add(u);
                              } else {
                                temp.remove(u);
                              }
                            }),
                            title: Text(
                              u,
                              style: TextStyle(color: scheme.onSurface),
                            ),
                            controlAffinity: ListTileControlAffinity.leading,
                          ),
                        )
                        .toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, Set<String>.from(temp)),
              child: const Text('Aplicar'),
            ),
          ],
        );
      },
    ),
  );
}
