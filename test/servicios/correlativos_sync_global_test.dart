import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/logica/caja_cobro_orchestrator.dart';
import 'package:bipenc/repositorios/remoto/ventas_correlativos_helper.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import '../servicio_backend_mock_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  ItemCarrito crearItemPrueba() => ItemCarrito(
        producto: Producto(
          id: 'prod-corr-1',
          skuCode: 'SKU-CORR-1',
          nombre: 'Cuaderno A4',
          presentaciones: const [],
        ),
        presentacion: Presentacion.unit,
        cantidad: 1,
      );

  group('VentasCorrelativosHelper - parsing y fallback offline', () {
    test('extraerNumeroCorrelativo parsea F001, B001 y NV01 correctamente', () {
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo('F001', 'F001-00007'),
        7,
      );
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo('f001', 'f001-00008'),
        8,
      );
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo('B001', 'B001-00002'),
        2,
      );
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo('NV01', 'NV01-00013'),
        13,
      );
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo(
          'B001',
          'B001-00000055',
        ),
        55,
      );
    });

    test('extraerNumeroCorrelativo ignora series distintas o formatos no numéricos', () {
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo('F001', 'B001-00099'),
        0,
      );
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo('F001', 'F001-INT-001'),
        0,
      );
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo(
          'F001',
          'T-POS-dev-123-456',
        ),
        0,
      );
      expect(
        VentasCorrelativosHelper.extraerNumeroCorrelativo('F001', null),
        0,
      );
    });

    test('obtenerUltimoNumeroSerieRemoto retorna 0 de forma segura sin cliente', () async {
      final helper = VentasCorrelativosHelper(
        clientProvider: () => throw StateError('No client'),
        maybeClientProvider: () => null,
      );
      expect(await helper.obtenerUltimoNumeroSerieRemoto('F001'), 0);
      expect(await helper.obtenerUltimoNumeroSerieRemoto(''), 0);
    });
  });

  group('RepositorioVentasLocal.sincronizarPisoCorrelativo', () {
    setUp(() async {
      await ServicioDbLocal.hardResetDatabase();
    });

    tearDown(() async {
      await ServicioDbLocal.hardResetDatabase();
    });

    test('actualiza piso en BD vacía y siguiente venta continúa en max + 1', () async {
      await RepositorioVentasLocal.sincronizarPisoCorrelativo('F001', 7);
      await RepositorioVentasLocal.sincronizarPisoCorrelativo('B001', 2);
      await RepositorioVentasLocal.sincronizarPisoCorrelativo('NV01', 13);

      final item = crearItemPrueba();
      final resF = await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [item],
        total: 10,
        subtotal: 8.47,
        igv: 1.53,
        aliasVendedor: 'cajero1',
        tipoComprobante: TipoComprobante.factura,
      );
      final resB = await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [item],
        total: 10,
        subtotal: 8.47,
        igv: 1.53,
        aliasVendedor: 'cajero1',
        tipoComprobante: TipoComprobante.boleta,
      );
      final resNV = await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [item],
        total: 10,
        subtotal: 8.47,
        igv: 1.53,
        aliasVendedor: 'cajero1',
        tipoComprobante: TipoComprobante.notaVenta,
      );

      expect(resF.correlativo, 'F001-00008');
      expect(resB.correlativo, 'B001-00003');
      expect(resNV.correlativo, 'NV01-00014');
    });

    test('nunca retrocede cuando remoto es menor que el contador local', () async {
      await RepositorioVentasLocal.sincronizarPisoCorrelativo('F001', 10);
      await RepositorioVentasLocal.sincronizarPisoCorrelativo('F001', 4);
      await RepositorioVentasLocal.sincronizarPisoCorrelativo('F001', 0);

      final resF = await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [crearItemPrueba()],
        total: 10,
        subtotal: 8.47,
        igv: 1.53,
        aliasVendedor: 'cajero1',
        tipoComprobante: TipoComprobante.factura,
      );

      expect(resF.correlativo, 'F001-00011');
    });
  });

  group('CajaCobroOrchestrator - sincronización global de correlativos', () {
    late MockProveedorBackend mockBackend;

    setUp(() async {
      await ServicioDbLocal.hardResetDatabase();
      mockBackend = MockProveedorBackend()..debeFallar = true;
      ServicioBackend.usarProveedor(mockBackend);
    });

    tearDown(() async {
      ServicioBackend.usarProveedor(ProveedorSupabase());
      await ServicioDbLocal.hardResetDatabase();
    });

    test('procesarVenta sincroniza piso remoto antes de reservar correlativo', () async {
      final remotos = {'F001': 7, 'B001': 2, 'NV01': 13};
      final orchestrator = CajaCobroOrchestrator(
        obtenerUltimoRemoto: (serie) async => remotos[serie] ?? 0,
      );

      final ventaF = await orchestrator.procesarVenta(
        items: [crearItemPrueba()],
        totalCobrar: 11.80,
        operacionGravada: 10.00,
        igv: 1.80,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.00,
        vuelto: 8.20,
        tipo: TipoComprobante.factura,
        docCliente: '20539028121',
        nombreCliente: 'EMPRESA SAC',
      );
      final ventaB = await orchestrator.procesarVenta(
        items: [crearItemPrueba()],
        totalCobrar: 11.80,
        operacionGravada: 10.00,
        igv: 1.80,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.00,
        vuelto: 8.20,
        tipo: TipoComprobante.boleta,
      );
      final ventaNV = await orchestrator.procesarVenta(
        items: [crearItemPrueba()],
        totalCobrar: 11.80,
        operacionGravada: 10.00,
        igv: 1.80,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.00,
        vuelto: 8.20,
        tipo: TipoComprobante.notaVenta,
      );

      expect(ventaF.correlativo, 'F001-00008');
      expect(ventaB.correlativo, 'B001-00003');
      expect(ventaNV.correlativo, 'NV01-00014');
    });

    test('procesarVenta continúa con contador local si consulta remota falla (offline)', () async {
      final orchestrator = CajaCobroOrchestrator(
        obtenerUltimoRemoto: (_) async => throw Exception('Sin conexión'),
      );

      final venta = await orchestrator.procesarVenta(
        items: [crearItemPrueba()],
        totalCobrar: 11.80,
        operacionGravada: 10.00,
        igv: 1.80,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.00,
        vuelto: 8.20,
        tipo: TipoComprobante.factura,
      );

      expect(venta.correlativo, 'F001-00001');
    });
  });
}
