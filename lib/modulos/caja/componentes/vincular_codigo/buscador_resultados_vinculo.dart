import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:flutter/material.dart';

/// Buscador y lista seleccionable de productos para vincular un código de barras.
class BuscadorResultadosVinculo extends StatelessWidget {
  /// Controlador del campo de texto de búsqueda.
  final TextEditingController controller;

  /// Indica si existe una búsqueda en progreso.
  final bool buscando;

  /// Callback invocado al cambiar el texto de búsqueda.
  final ValueChanged<String> onChanged;

  /// Lista de productos encontrados para la consulta actual.
  final List<Producto> resultados;

  /// Producto seleccionado actualmente por el usuario.
  final Producto? seleccionado;

  /// Callback invocado al tocar un producto de la lista.
  final ValueChanged<Producto> onSeleccionar;

  /// Crea el buscador con resultados seleccionables para vinculación.
  const BuscadorResultadosVinculo({
    super.key,
    required this.controller,
    required this.buscando,
    required this.onChanged,
    required this.resultados,
    required this.seleccionado,
    required this.onSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CampoBusquedaVinculo(
          controller: controller,
          buscando: buscando,
          onChanged: onChanged,
        ),
        const SizedBox(height: 12),
        if (resultados.isNotEmpty)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.35,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: resultados.length,
              itemBuilder: (_, i) {
                final producto = resultados[i];
                return _ResultadoItemVinculo(
                  producto: producto,
                  isSelected: seleccionado?.id == producto.id,
                  onTap: () => onSeleccionar(producto),
                );
              },
            ),
          )
        else if (!buscando && controller.text.length >= 2)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Sin resultados',
              style: TextStyle(color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

class _CampoBusquedaVinculo extends StatelessWidget {
  final TextEditingController controller;
  final bool buscando;
  final ValueChanged<String> onChanged;

  const _CampoBusquedaVinculo({
    required this.controller,
    required this.buscando,
    required this.onChanged,
  });

  OutlineInputBorder _borde(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      autofocus: true,
      style: TextStyle(color: cs.onSurface),
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Buscar producto por nombre, marca o SKU...',
        hintStyle: TextStyle(color: cs.onSurfaceVariant),
        prefixIcon: Icon(Icons.search, color: cs.primary, size: 20),
        suffixIcon: buscando
            ? Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: cs.primary,
                  ),
                ),
              )
            : null,
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        border: _borde(cs.outline),
        enabledBorder: _borde(cs.outline),
        focusedBorder: _borde(cs.primary, width: 1.5),
      ),
    );
  }
}

class _ResultadoItemVinculo extends StatelessWidget {
  final Producto producto;
  final bool isSelected;
  final VoidCallback onTap;

  const _ResultadoItemVinculo({
    required this.producto,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color:
                isSelected ? cs.primaryContainer : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? cs.primary : cs.outline,
            ),
          ),
          child: Row(
            children: [
              if (isSelected)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: cs.primary,
                    size: 18,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      producto.nombre,
                      style: TextStyle(
                        color:
                            isSelected ? cs.onPrimaryContainer : cs.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (producto.marca.isNotEmpty)
                      Text(
                        producto.marca,
                        style: TextStyle(
                          color: isSelected
                              ? cs.onPrimaryContainer.withValues(alpha: 0.8)
                              : cs.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                producto.precioBase > 0
                    ? 'S/.${producto.precioBase.toStringAsFixed(2)}'
                    : '',
                style: TextStyle(
                  color: cs.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
