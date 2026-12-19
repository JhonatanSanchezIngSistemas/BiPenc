import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Sección aislada de búsqueda y resultados para el punto de venta.
class SeccionEscaneo extends StatelessWidget {
  /// Controlador del campo de búsqueda.
  final TextEditingController searchCtrl;

  /// Indica si hay una búsqueda en curso.
  final bool buscando;

  /// Lista de productos encontrados.
  final List<Producto> resultados;

  /// Expande la lista de resultados al espacio disponible (vista 2 columnas).
  final bool expandirResultados;

  /// Callback al cambiar el texto de búsqueda.
  final ValueChanged<String> onQueryChanged;

  /// Callback para limpiar la búsqueda.
  final VoidCallback onClear;

  /// Callback al tocar un producto para agregarlo al carrito.
  final void Function(Producto) onTapProducto;

  /// Callback al mantener presionado un producto para ver su detalle.
  final void Function(Producto) onDetalleProducto;

  /// Callback opcional para abrir el escáner desde el campo de búsqueda.
  final VoidCallback? onEscanear;

  /// Callback opcional para cerrar la barra desplegable de búsqueda.
  final VoidCallback? onCerrar;

  /// Enfoca automáticamente el campo al desplegarse.
  final bool autofocus;

  /// Nodo de foco opcional para controlar el enfoque externamente.
  final FocusNode? focusNode;

  /// Constructor estándar.
  const SeccionEscaneo({
    super.key,
    required this.searchCtrl,
    required this.buscando,
    required this.resultados,
    this.expandirResultados = false,
    required this.onQueryChanged,
    required this.onClear,
    required this.onTapProducto,
    required this.onDetalleProducto,
    this.onEscanear,
    this.onCerrar,
    this.autofocus = false,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final listaResultados = _buildResultados(cs);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: _buildBarraBusqueda(cs),
        ),
        if (resultados.isNotEmpty)
          expandirResultados ? Expanded(child: listaResultados) : listaResultados,
      ],
    );
  }

  Widget _buildBarraBusqueda(ColorScheme cs) {
    final campo = _buildCampoBusqueda(cs);
    if (onCerrar == null) return campo;
    return Row(
      children: [
        IconButton(
          onPressed: onCerrar,
          tooltip: 'Cerrar búsqueda',
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          padding: EdgeInsets.zero,
          icon: Icon(Icons.arrow_back_rounded, color: cs.onSurface),
        ),
        const SizedBox(width: 4),
        Expanded(child: campo),
      ],
    );
  }

  Widget _buildCampoBusqueda(ColorScheme cs) {
    return TextField(
      controller: searchCtrl,
      focusNode: focusNode,
      autofocus: autofocus,
      style: TextStyle(color: cs.onSurface, fontSize: 13),
      onChanged: onQueryChanged,
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        hintText: 'Buscar por nombre, SKU o marca...',
        hintStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        prefixIcon: Icon(Icons.search, color: cs.primary, size: 20),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (buscando)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: cs.primary,
                  ),
                ),
              ),
            if (searchCtrl.text.isNotEmpty)
              IconButton(
                icon: Icon(Icons.clear, color: cs.onSurfaceVariant, size: 20),
                onPressed: onClear,
              ),
            if (onEscanear != null)
              IconButton(
                icon: Icon(
                  Icons.qr_code_scanner_rounded,
                  color: cs.primary,
                  size: 20,
                ),
                tooltip: 'Escanear código',
                onPressed: onEscanear,
              ),
          ],
        ),
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: cs.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: cs.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: cs.primary, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildResultados(ColorScheme cs) {
    return Container(
      constraints:
          expandirResultados ? null : const BoxConstraints(maxHeight: 220),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline),
      ),
      child: ListView.separated(
        shrinkWrap: !expandirResultados,
        itemCount: resultados.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: cs.outline),
        itemBuilder: (_, i) => _buildResultadoTile(resultados[i], cs),
      ),
    );
  }

  Widget _buildResultadoTile(Producto p, ColorScheme cs) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      leading: ImagenRobusta(
        imagePath: p.imagenPath,
        width: 44,
        height: 44,
        borderRadius: BorderRadius.circular(8),
      ),
      title: Text(
        p.nombre,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: cs.onSurface,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${p.marca} • ${p.categoria}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            p.precioBase <= 0
                ? 'Sin precio'
                : 'S/.${p.precioBase.toStringAsFixed(2)}',
            style: TextStyle(
              color: p.precioBase <= 0 ? TokensColor.advertencia : cs.primary,
              fontWeight: FontWeight.bold,
              fontSize: 13,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (p.precioMayorista < p.precioBase && p.precioMayorista > 0)
            Text(
              'May: S/.${p.precioMayorista.toStringAsFixed(2)}',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 10,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
      onTap: () => onTapProducto(p),
      onLongPress: () => onDetalleProducto(p),
    );
  }
}
