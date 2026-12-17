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
    final stock = producto.stockActual;
    final sinStock = stock <= 0;
    final stockBajo = stock > 0 && stock <= 5;
    final etiquetaFaltante = CompletitudProducto.etiquetaCorta(producto);
    final incompleto = etiquetaFaltante.isNotEmpty;
    final borderColor = incompleto
        ? TokensColor.advertencia
        : (stockBajo ? TokensColor.error : TokensColor.borde);

    final imagen = ImagenRobusta(
      imagePath: producto.imagenPath,
      width: 240,
      fit: BoxFit.cover,
    );

    return Card(
      color: TokensColor.superficie,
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
                    color: TokensColor.superficieElevada,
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
                  _buildBadgeStock(sinStock, stockBajo, stock),
                  if (producto.estado == 'BORRADOR' || incompleto)
                    _buildBadgeEstado(incompleto, etiquetaFaltante),
                ],
              ),
            ),
            _buildPieProducto(),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgeStock(bool sinStock, bool stockBajo, int stock) {
    return Positioned(
      top: 6,
      right: 6,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: stockBajo
              ? TokensColor.errorContenedor
              : TokensColor.superficie.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: stockBajo ? TokensColor.error : TokensColor.borde,
            width: 0.8,
          ),
        ),
        child: Text(
          sinStock
              ? 'Sin stock'
              : (stockBajo ? 'Pocos: $stock' : 'Stock: $stock'),
          style: TextStyle(
            color: sinStock
                ? TokensColor.textoMuted
                : (stockBajo ? TokensColor.errorTexto : TokensColor.primario),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildBadgeEstado(bool incompleto, String etiquetaFaltante) {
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
                ? TokensColor.advertenciaContenedor
                : TokensColor.doradoContenedor,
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
                  ? TokensColor.advertenciaTexto
                  : TokensColor.doradoTexto,
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPieProducto() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            producto.nombre,
            style: const TextStyle(
              color: TokensColor.textoPrimario,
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
                      : TokensColor.primario,
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
              if (producto.precioMayorista < producto.precioBase &&
                  producto.precioMayorista > 0)
                Text(
                  'May S/.${producto.precioMayorista.toStringAsFixed(2)}',
                  style: const TextStyle(
                      color: TokensColor.doradoTexto, fontSize: 10),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
