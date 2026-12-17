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
    final sesion = ServicioSesion();
    final rawRol = (sesion.perfil?.rol ?? '').toUpperCase();
    final esAlmacen = rawRol == RolesApp.server || rawRol == 'ALMACEN';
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
              _buildHandle(),
              _buildImagenPreview(context),
              const SizedBox(height: 14),
              Text(
                producto.nombre,
                style: const TextStyle(
                  color: TokensColor.textoPrimario,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _chipInfo('SKU: ${producto.skuCode}'),
                  _chipInfo(producto.categoria),
                  if (producto.marca.isNotEmpty) _chipInfo(producto.marca),
                  if (producto.pisoAlmacen != null ||
                      producto.cajaContenedor != null)
                    _chipInfo(producto.ubicacionDisplay),
                ],
              ),
              const SizedBox(height: 12),
              if (CompletitudProducto.esIncompleto(producto)) ...[
                _buildAlertaIncompleto(CompletitudProducto.faltantes(producto)),
                const SizedBox(height: 10),
              ],
              _buildPreciosYStock(),
              if (producto.descripcion != null &&
                  producto.descripcion!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  producto.descripcion!.trim(),
                  style: const TextStyle(
                    color: TokensColor.textoSecundario,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AccionesDetalleProducto(
                esAdmin: esAdmin,
                esAlmacen: esAlmacen,
                onEditar: onEditar,
                onEliminar: onEliminar,
                onAgregarVenta: onAgregarVenta,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: TokensColor.borde,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildImagenPreview(BuildContext context) {
    return GestureDetector(
      onTap: () => abrirImagenProductoCompleta(context, producto.imagenPath),
      child: Container(
        width: double.infinity,
        height: 230,
        decoration: BoxDecoration(
          color: TokensColor.superficieElevada,
          borderRadius: TokensRadio.lg,
          border: Border.all(color: TokensColor.borde),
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
                  color: TokensColor.primario.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.zoom_out_map,
                    color: Colors.white, size: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipInfo(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: TokensColor.superficieElevada,
        borderRadius: TokensRadio.sm,
        border: Border.all(color: TokensColor.borde),
      ),
      child: Text(label,
          style: const TextStyle(
              color: TokensColor.textoSecundario, fontSize: 11)),
    );
  }

  Widget _buildAlertaIncompleto(List<String> faltantes) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: TokensColor.advertenciaContenedor,
        borderRadius: TokensRadio.md,
        border: Border.all(color: TokensColor.advertencia, width: 1.2),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: TokensColor.advertenciaTexto, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Falta completar: ${faltantes.join(', ')}',
              style: const TextStyle(
                color: TokensColor.advertenciaTexto,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreciosYStock() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TokensColor.superficieElevada,
        borderRadius: TokensRadio.md,
        border: Border.all(color: TokensColor.borde),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _datoCol(
            'Unidad',
            producto.precioBase > 0
                ? 'S/.${producto.precioBase.toStringAsFixed(2)}'
                : 'Sin precio',
            TokensColor.primario,
          ),
          if (producto.precioMayorista > 0)
            _datoCol(
              'Mayorista',
              'S/.${producto.precioMayorista.toStringAsFixed(2)}',
              TokensColor.doradoTexto,
            ),
          _datoCol(
            'Stock',
            '${producto.stockActual}',
            producto.stockActual > 0
                ? TokensColor.textoPrimario
                : TokensColor.error,
          ),
        ],
      ),
    );
  }

  Widget _datoCol(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: TokensColor.textoSecundario, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 15)),
      ],
    );
  }
}
