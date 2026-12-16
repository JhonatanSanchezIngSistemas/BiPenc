import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/utilidades/completitud_producto.dart';

void main() {
  group('CompletitudProducto', () {
    test('producto completo no reporta faltantes', () {
      final prod = Producto(
        id: '301',
        skuCode: 'JC-301',
        nombre: 'Lazo Navideño Terciopelo',
        descripcion: 'Lazo rojo de terciopelo 150x50 cm',
        imagenPath: '/catalogo/navidad/nav-lazos-terciopelo-gigante.webp',
        stockActual: 12,
        presentaciones: [
          Presentacion(
            id: 'unid',
            skuCode: 'JC-301',
            name: 'Unitario',
            conversionFactor: 1,
            prices: [PuntoPrecio(type: 'NORMAL', amount: 25.0)],
          ),
          Presentacion(
            id: 'mayo',
            skuCode: 'JC-301',
            name: 'Mayorista',
            conversionFactor: 12,
            prices: [PuntoPrecio(type: 'WHOLESALE', amount: 21.5)],
          ),
        ],
      );

      expect(CompletitudProducto.esIncompleto(prod), isFalse);
      expect(CompletitudProducto.faltantes(prod), isEmpty);
      expect(CompletitudProducto.etiquetaCorta(prod), isEmpty);
    });

    test('producto sin precio unitario reporta Falta Precio', () {
      final prod = Producto(
        id: '401',
        skuCode: 'ALM-401',
        nombre: 'Máscara Pennywise con luces',
        descripcion: 'Con luces LED',
        imagenPath: '/catalogo/produccion/NEW_20261119_164935.webp',
        stockActual: 13,
        presentaciones: [
          Presentacion(
            id: 'unid',
            skuCode: 'ALM-401',
            name: 'Unitario',
            conversionFactor: 1,
            prices: [PuntoPrecio(type: 'NORMAL', amount: 0.0)],
          ),
          Presentacion(
            id: 'mayo',
            skuCode: 'ALM-401',
            name: 'Mayorista',
            conversionFactor: 12,
            prices: [PuntoPrecio(type: 'WHOLESALE', amount: 15.0)],
          ),
        ],
      );

      expect(CompletitudProducto.esIncompleto(prod), isTrue);
      expect(CompletitudProducto.faltantes(prod), ['Precio']);
      expect(CompletitudProducto.etiquetaCorta(prod), 'Falta Precio');
    });

    test('producto vacío reporta todos los campos faltantes y etiqueta resumida', () {
      final prod = Producto(
        id: '999',
        skuCode: 'ALM-999',
        nombre: 'Producto borrador',
        stockActual: 0,
      );

      final faltantes = CompletitudProducto.faltantes(prod);
      expect(faltantes, ['Precio', 'Mayorista', 'Stock', 'Detalle', 'Foto']);
      expect(
        CompletitudProducto.etiquetaCorta(prod),
        'Faltan 5: Precio, Mayorista',
      );
    });
  });
}
