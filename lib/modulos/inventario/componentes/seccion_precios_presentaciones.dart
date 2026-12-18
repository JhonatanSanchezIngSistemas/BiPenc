import 'package:flutter/material.dart';
import 'campos_formulario_producto.dart';
import 'borrador_presentacion.dart';

class SeccionPreciosPresentaciones extends StatelessWidget {
  final TextEditingController precioBaseCtrl;
  final TextEditingController precioMayoristaCtrl;
  final TextEditingController precioEspecialCtrl;
  final List<BorradorPresentacion> presentaciones;
  final VoidCallback onAgregarPresentacion;
  final void Function(int index) onEliminarPresentacion;

  const SeccionPreciosPresentaciones({
    super.key,
    required this.precioBaseCtrl,
    required this.precioMayoristaCtrl,
    required this.precioEspecialCtrl,
    required this.presentaciones,
    required this.onAgregarPresentacion,
    required this.onEliminarPresentacion,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: CamposFormularioProducto.campoPrecio(
                context,
                precioBaseCtrl,
                'Precio Unitario *',
                validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                    ? 'Requerido'
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CamposFormularioProducto.campoPrecio(
                  context, precioMayoristaCtrl, 'Precio Mayorista'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: CamposFormularioProducto.campoPrecio(
                context,
                precioEspecialCtrl,
                'Precio Especial / Distribuidor',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ExpansionTile(
          collapsedIconColor: cs.onSurfaceVariant,
          iconColor: cs.primary,
          title: Text('Presentaciones adicionales (dinámicas)',
              style: TextStyle(color: cs.onSurface)),
          subtitle: Text(
              'Opcional: agrega las que necesites (docena, pack, caja, resma...)',
              style: TextStyle(color: cs.onSurfaceVariant)),
          children: [
            ...presentaciones.asMap().entries.map((entry) {
              final index = entry.key;
              final p = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cs.outline),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: CamposFormularioProducto.campo(
                              context,
                              p.nombreCtrl,
                              'Nombre presentación ${index + 1}',
                              Icons.inventory_2_outlined,
                              hint: 'Ej: Pack x25 / Docena / Caja x50',
                            ),
                          ),
                          IconButton(
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            tooltip: 'Eliminar presentación',
                            onPressed: () => onEliminarPresentacion(index),
                            icon: Icon(Icons.delete_outline, color: cs.error),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: CamposFormularioProducto.campoNumero(
                              context,
                              p.factorCtrl,
                              'Factor (unidades)',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: CamposFormularioProducto.campoPrecio(
                              context,
                              p.precioCtrl,
                              'Precio presentación',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: onAgregarPresentacion,
                icon: const Icon(Icons.add),
                label: const Text('Agregar presentación'),
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ],
    );
  }
}
