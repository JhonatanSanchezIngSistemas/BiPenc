import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/completitud_producto.dart';
import 'acciones_detalle_producto.dart';

/// Hoja modal inferior con el detalle, precios, stock y acciones por rol
/// de un producto del inventario.
class SheetDetalleProducto extends StatelessWidget {
  final Producto producto;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;
  final VoidCallback onAgregarVenta;

  const SheetDetalleProducto({
    super.key,
    required this.producto,
    required this.onEditar,
    required this.onEliminar,
    required this.onAgregarVenta,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sesion = ServicioSesion();
    final rawRol = (sesion.perfil?.rol ?? '').toUpperCase();
    final esAlmacen =
        sesion.rol == RolesApp.almacen || rawRol == 'ALMACEN';
    final esAdmin = sesion.puedeGestionarProductos && !esAlmacen;
    final maxH = MediaQuery.of(context).size.height * 0.85;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHandle(context),
              _buildImagenPreview(context),
              const SizedBox(height: 14),
              Text(
                producto.nombre,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _chipInfo(context, 'SKU: ${producto.skuCode}'),
                  _chipInfo(context, producto.categoria),
                  if (producto.marca.isNotEmpty)
                    _chipInfo(context, producto.marca),
                  if (producto.pisoAlmacen != null ||
                      producto.cajaContenedor != null)
                    _chipInfo(context, producto.ubicacionDisplay),
                ],
              ),
              const SizedBox(height: 12),
              if (CompletitudProducto.esIncompleto(producto)) ...[
                _buildAlertaIncompleto(
                    context, CompletitudProducto.faltantes(producto)),
                const SizedBox(height: 10),
              ],
              _buildPreciosYStock(context),
              if (producto.descripcion != null &&
                  producto.descripcion!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  producto.descripcion!.trim(),
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _buildAcciones(context, esAdmin, esAlmacen),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAcciones(BuildContext context, bool esAdmin, bool esAlmacen) {
    final scheme = Theme.of(context).colorScheme;
    final estiloPrimario = FilledButton.styleFrom(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      minimumSize: const Size(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    final estiloSecundario = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );

    if (!esAdmin && !esAlmacen) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton.icon(
          onPressed: onAgregarVenta,
          icon: const Icon(Icons.add_shopping_cart),
          label: const Text('Agregar a Caja'),
          style: estiloPrimario,
        ),
      );
    }
    if (esAlmacen) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton.icon(
          onPressed: onEditar,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Editar'),
          style: estiloPrimario,
        ),
      );
    }
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: onAgregarVenta,
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('Agregar a Caja'),
                style: estiloPrimario,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onEditar,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar'),
                style: estiloSecundario,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: onEliminar,
            icon: Icon(Icons.delete_outline, color: scheme.error),
            label: Text(
              'Eliminar producto',
              style: TextStyle(color: scheme.error),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              side: BorderSide(color: scheme.error.withValues(alpha: 0.6)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHandle(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: scheme.outline,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildImagenPreview(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => abrirImagenProductoCompleta(context, producto.imagenPath),
      child: Container(
        width: double.infinity,
        height: 230,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: TokensRadio.lg,
          border: Border.all(color: scheme.outline),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ImagenRobusta(
              imagePath: producto.imagenPath,
              width: double.infinity,
              height: 230,
              fit: BoxFit.contain,
              borderRadius: TokensRadio.lg,
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.zoom_out_map,
                    color: scheme.onPrimary, size: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipInfo(BuildContext context, String label) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: TokensRadio.sm,
        border: Border.all(color: scheme.outline),
      ),
      child: Text(label,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11)),
    );
  }

  Widget _buildAlertaIncompleto(BuildContext context, List<String> faltantes) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? const Color(0xFFFCD34D) : TokensColor.advertenciaTexto;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? TokensColor.advertencia.withValues(alpha: 0.18)
            : TokensColor.advertenciaContenedor,
        borderRadius: TokensRadio.md,
        border: Border.all(color: TokensColor.advertencia, width: 1.2),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: fg, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Falta completar: ${faltantes.join(', ')}',
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreciosYStock(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: TokensRadio.md,
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _datoCol(
            context,
            'Unidad',
            producto.precioBase > 0
                ? 'S/.${producto.precioBase.toStringAsFixed(2)}'
                : 'Sin precio',
            scheme.primary,
          ),
          if (producto.precioMayorista > 0)
            _datoCol(
              context,
              'Mayorista',
              'S/.${producto.precioMayorista.toStringAsFixed(2)}',
              isDark ? const Color(0xFFFDE68A) : TokensColor.doradoTexto,
            ),
          _datoCol(
            context,
            'Stock',
            '${producto.stockActual}',
            producto.stockActual > 0 ? scheme.onSurface : scheme.error,
          ),
        ],
      ),
    );
  }

  Widget _datoCol(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 15)),
      ],
    );
  }
}
