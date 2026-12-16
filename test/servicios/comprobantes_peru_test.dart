import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('Comprobantes Estandar Peru Tests', () {
    setUp(() async {
      await ServicioDbLocal.hardResetDatabase();
    });

    tearDown(() async {
      await ServicioDbLocal.hardResetDatabase();
    });

    test('guardarVentaPendienteAtomica genera serie NV01 para Nota de Venta', () async {
      final item = ItemCarrito(
        producto: Producto(
          id: 'prod-001',
          skuCode: 'SKU01',
          nombre: 'Mascara Pennywise',
          presentaciones: const [],
        ),
        presentacion: Presentacion.unit,
        cantidad: 1,
      );

      final resNota = await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [item],
        total: 23.50,
        subtotal: 19.92,
        igv: 3.58,
        aliasVendedor: 'cajero1',
        tipoComprobante: TipoComprobante.notaVenta,
      );

      expect(resNota.correlativo, startsWith('NV01-'));
      expect(resNota.correlativo, equals('NV01-00001'));

      final resBoleta = await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [item],
        total: 23.50,
        subtotal: 19.92,
        igv: 3.58,
        aliasVendedor: 'cajero1',
        tipoComprobante: TipoComprobante.boleta,
      );

      expect(resBoleta.correlativo, startsWith('B001-'));
      expect(resBoleta.correlativo, equals('B001-00001'));

      final resFactura = await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [item],
        total: 23.50,
        subtotal: 19.92,
        igv: 3.58,
        aliasVendedor: 'cajero1',
        documentoCliente: '20539028121',
        nombreCliente: 'EMPRESA SAC',
        tipoComprobante: TipoComprobante.factura,
      );

      expect(resFactura.correlativo, startsWith('F001-'));
      expect(resFactura.correlativo, equals('F001-00001'));
    });

    test('renderTicketPreview incluye leyenda legal obligatoria para Nota de Venta', () {
      final item = ItemCarrito(
        producto: Producto(
          id: 'prod-001',
          skuCode: 'SKU01',
          nombre: 'Mascara Pennywise',
          presentaciones: const [],
        ),
        presentacion: Presentacion.unit,
        cantidad: 1,
      );

      final preview = ServicioImpresion.buildTicketPreview(
        items: [item],
        total: 23.50,
        serie: 'NV01',
        correlativo: 'NV01-00001',
        tipo: 'NOTA DE VENTA',
      );

      expect(preview, contains('NOTA DE VENTA'));
      expect(preview, contains('ESTE DOCUMENTO NO TIENE VALIDEZ TRIBUTARIA'));
      expect(preview, isNot(contains('QR: SI')));
    });
  });
}
