import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/base/constantes/estados_producto.dart';

void main() {
  group('Flujo de Borradores Rápidos de Productos con Foto', () {
    test('Creación de producto borrador solo con foto y sin precio obligatorio', () {
      final borrador = Producto(
        id: 'JC-99001',
        skuCode: 'JC-99001',
        nombre: 'Prenda Borrador (14:58 16/11)',
        marca: 'Jean Claudio',
        categoria: 'General',
        presentaciones: [
          Presentacion(
            id: 'unid',
            skuCode: 'JC-99001',
            name: 'Unidad',
            conversionFactor: 1,
            prices: [PuntoPrecio(type: 'NORMAL', amount: 0.0)],
          ),
        ],
        imagenPath: '/data/user/0/com.jeanclaudio.pos/cache/prenda_01.webp',
        estado: EstadoProducto.borrador,
      );

      expect(borrador.id, 'JC-99001');
      expect(borrador.estado, EstadoProducto.borrador);
      expect(borrador.precioBase, 0.0);
      expect(borrador.imagenPath, isNotNull);
      expect(EstadoProducto.esVendible(borrador.estado), isFalse);
    });

    test('Transición de Borrador a Producto Verificado con precio', () {
      final borrador = Producto(
        id: 'JC-99002',
        skuCode: 'JC-99002',
        nombre: 'Prenda Borrador',
        marca: 'Jean Claudio',
        categoria: 'General',
        presentaciones: [
          Presentacion(
            id: 'unid',
            skuCode: 'JC-99002',
            name: 'Unidad',
            conversionFactor: 1,
            prices: [PuntoPrecio(type: 'NORMAL', amount: 0.0)],
          ),
        ],
        imagenPath: '/data/cache/prenda_02.webp',
        estado: EstadoProducto.borrador,
      );

      expect(EstadoProducto.esVendible(borrador.estado), isFalse);

      final verificado = borrador.copyWith(
        nombre: 'Vestido Casual Floreado',
        estado: EstadoProducto.verificado,
        presentaciones: [
          Presentacion(
            id: 'unid',
            skuCode: 'JC-99002',
            name: 'Unidad',
            conversionFactor: 1,
            prices: [PuntoPrecio(type: 'NORMAL', amount: 48.0)],
          ),
        ],
      );

      expect(verificado.nombre, 'Vestido Casual Floreado');
      expect(verificado.precioBase, 48.0);
      expect(verificado.estado, EstadoProducto.verificado);
      expect(EstadoProducto.esVendible(verificado.estado), isTrue);
    });

    test('Registro físico en almacén: Piso, Caja, Campaña y Stock', () {
      final productoAlmacen = Producto(
        id: 'JC-HW-01',
        skuCode: 'JC-HW-01',
        nombre: 'Disfraz Halloween Talla 4',
        marca: 'Jean Claudio',
        categoria: 'Disfraces',
        pisoAlmacen: 'Piso 3',
        cajaContenedor: 'Caja #12',
        campanaTemporada: 'Halloween',
        stockActual: 24,
      );

      expect(productoAlmacen.pisoAlmacen, 'Piso 3');
      expect(productoAlmacen.cajaContenedor, 'Caja #12');
      expect(productoAlmacen.campanaTemporada, 'Halloween');
      expect(productoAlmacen.stockActual, 24);
      expect(productoAlmacen.ubicacionDisplay, 'Piso 3 > Caja #12 > [Halloween]');

      final json = productoAlmacen.toJson();
      expect(json['piso_almacen'], 'Piso 3');
      expect(json['caja_contenedor'], 'Caja #12');
      expect(json['campana_temporada'], 'Halloween');
      expect(json['stock_actual'], 24);

      final reconstruido = Producto.fromJson(json);
      expect(reconstruido.ubicacionDisplay, 'Piso 3 > Caja #12 > [Halloween]');
      expect(reconstruido.stockActual, 24);
    });
  });
}
