import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/completitud_producto.dart';

/// Tarjeta visual de producto para la grilla del inventario.
class TarjetaProductoInventario extends StatelessWidget {
  final Producto producto;
  final VoidCallback onTap;

  const TarjetaProductoInventario({
    super.key,
    required this.producto,
    required this.onTap,
  });

  static const ColorFilter _grisSinStock = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stock = producto.stockActual;
    final sinStock = stock <= 0;
    final stockBajo = stock > 0 && stock <= 5;
    final etiquetaFaltante = CompletitudProducto.etiquetaCorta(producto);
    final incompleto = etiquetaFaltante.isNotEmpty;
    final borderColor = incompleto
        ? TokensColor.advertencia
        : (stockBajo ? scheme.error : scheme.outline);

    final imagen = ImagenRobusta(
      imagePath: producto.imagenPath,
      width: 240,
      fit: BoxFit.cover,
    );

    return Card(
      color: scheme.surface,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: TokensRadio.md,
        side: BorderSide(
          color: borderColor,
          width: incompleto ? 1.8 : (stockBajo ? 1.6 : 1),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: scheme.surfaceContainerHighest,
                    child: sinStock
                        ? Opacity(
                            opacity: 0.6,
                            child: ColorFiltered(
                              colorFilter: _grisSinStock,
                              child: imagen,
                            ),
                          )
                        : imagen,
                  ),
                  _buildBadgeStock(context, sinStock, stockBajo, stock),
                  if (producto.estado == 'BORRADOR' || incompleto)
                    _buildBadgeEstado(context, incompleto, etiquetaFaltante),
                ],
              ),
            ),
            _buildPieProducto(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgeStock(
    BuildContext context,
    bool sinStock,
    bool stockBajo,
    int stock,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      top: 6,
      right: 6,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: stockBajo
              ? scheme.errorContainer
              : scheme.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: stockBajo ? scheme.error : scheme.outline,
            width: 0.8,
          ),
        ),
        child: Text(
          sinStock
              ? 'Sin stock'
              : (stockBajo ? 'Pocos: $stock' : 'Stock: $stock'),
          style: TextStyle(
            color: sinStock
                ? scheme.onSurfaceVariant
                : (stockBajo ? scheme.onErrorContainer : scheme.primary),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildBadgeEstado(
    BuildContext context,
    bool incompleto,
    String etiquetaFaltante,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Positioned(
      top: 6,
      left: 6,
      right: 68,
      child: Align(
        alignment: Alignment.topLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: incompleto
                ? (isDark
                    ? TokensColor.advertencia.withValues(alpha: 0.18)
                    : TokensColor.advertenciaContenedor)
                : (isDark
                    ? TokensColor.dorado.withValues(alpha: 0.18)
                    : TokensColor.doradoContenedor),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: incompleto ? TokensColor.advertencia : TokensColor.dorado,
              width: 0.8,
            ),
          ),
          child: Text(
            producto.estado == 'BORRADOR' && incompleto
                ? 'BORRADOR · $etiquetaFaltante'
                : (incompleto ? etiquetaFaltante : 'BORRADOR'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: incompleto
                  ? (isDark
                      ? const Color(0xFFFCD34D)
                      : TokensColor.advertenciaTexto)
                  : (isDark
                      ? const Color(0xFFFDE68A)
                      : TokensColor.doradoTexto),
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPieProducto(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            producto.nombre,
            style: TextStyle(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              height: 1.2,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                producto.precioBase <= 0
                    ? 'Sin precio'
                    : 'S/.${producto.precioBase.toStringAsFixed(2)}',
                style: TextStyle(
                  color: producto.precioBase <= 0
                      ? TokensColor.advertencia
                      : scheme.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
              if (producto.precioMayorista < producto.precioBase &&
                  producto.precioMayorista > 0)
                Text(
                  'May S/.${producto.precioMayorista.toStringAsFixed(2)}',
                  style: TextStyle(
                      color: isDark
                          ? const Color(0xFFFDE68A)
                          : TokensColor.doradoTexto,
                      fontSize: 10),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
