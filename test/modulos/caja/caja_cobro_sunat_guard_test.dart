import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/logica/caja_cobro_orchestrator.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/sunat/servicio_sunat.dart';
import '../../servicio_backend_mock_test.dart';

class _MockBackendConDocId extends MockProveedorBackend {
  (bool, String?)? respuestaCustom;
  Venta? ultimaVentaInsertada;

  @override
  Future<(bool success, String? docId)> insertarVentaWaterfall(
    Venta venta,
  ) async {
    ultimaVentaInsertada = venta;
    if (respuestaCustom != null) return respuestaCustom!;
    return super.insertarVentaWaterfall(venta);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  ItemCarrito crearItem() => ItemCarrito(
        producto: Producto(
          id: 'prod-guard-1',
          skuCode: 'SKU-GUARD-1',
          nombre: 'Borrador Blanco',
          presentaciones: const [],
        ),
        presentacion: Presentacion.unit,
        cantidad: 1,
      );

  group('CajaCobroOrchestrator - blindaje contra emisión SUNAT cruzada', () {
    late _MockBackendConDocId mockBackend;

    setUp(() async {
      await ServicioDbLocal.hardResetDatabase();
      mockBackend = _MockBackendConDocId();
      ServicioBackend.usarProveedor(mockBackend);
    });

    tearDown(() async {
      ServicioBackend.usarProveedor(ProveedorSupabase());
      await ServicioDbLocal.hardResetDatabase();
    });

    test('NUNCA invoca emitirComprobante si falla INSERT en Supabase', () async {
      mockBackend.respuestaCustom = (false, 'duplicate key or network error');
      var llamadasSunat = 0;

      final orchestrator = CajaCobroOrchestrator(
        obtenerUltimoRemoto: (_) async => 0,
        emitirComprobanteRemoto: ({
          required venta,
          required ventaIdSupabase,
          direccionCliente,
        }) async {
          llamadasSunat++;
          return null;
        },
      );

      final venta = await orchestrator.procesarVenta(
        items: [crearItem()],
        totalCobrar: 11.80,
        operacionGravada: 10.00,
        igv: 1.80,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.00,
        vuelto: 8.20,
        tipo: TipoComprobante.boleta,
      );

      expect(venta.synced, isFalse);
      expect(venta.hashCpb, isNull);
      expect(llamadasSunat, 0);
    });

    test('NUNCA invoca emitirComprobante si syncSuccess=true pero docId está vacío', () async {
      mockBackend.respuestaCustom = (true, '   ');
      var llamadasSunat = 0;

      final orchestrator = CajaCobroOrchestrator(
        obtenerUltimoRemoto: (_) async => 0,
        emitirComprobanteRemoto: ({
          required venta,
          required ventaIdSupabase,
          direccionCliente,
        }) async {
          llamadasSunat++;
          return null;
        },
      );

      final venta = await orchestrator.procesarVenta(
        items: [crearItem()],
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

      expect(venta.synced, isTrue);
      expect(llamadasSunat, 0);
    });

    test('invoca emitirComprobante exactamente una vez cuando syncSuccess=true y docId válido', () async {
      mockBackend.respuestaCustom = (true, '11111111-2222-4333-8444-555555555555');
      String? idRecibido;

      final orchestrator = CajaCobroOrchestrator(
        obtenerUltimoRemoto: (_) async => 0,
        emitirComprobanteRemoto: ({
          required venta,
          required ventaIdSupabase,
          direccionCliente,
        }) async {
          idRecibido = ventaIdSupabase;
          return const ResultadoEmisionSunat(
            estadoSunat: 'aceptado',
            provider: 'mock',
            sunatHash: 'HASH-OK-123',
          );
        },
      );

      final venta = await orchestrator.procesarVenta(
        items: [crearItem()],
        totalCobrar: 11.80,
        operacionGravada: 10.00,
        igv: 1.80,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.00,
        vuelto: 8.20,
        tipo: TipoComprobante.boleta,
        esAdminOverride: true,
      );

      expect(venta.synced, isTrue);
      expect(idRecibido, '11111111-2222-4333-8444-555555555555');
      expect(venta.hashCpb, 'HASH-OK-123');
    });

    test('no-admin en Factura/Boleta NO emite a SUNAT y deja estadoSunat == pendiente_aprobacion', () async {
      mockBackend.respuestaCustom = (true, '11111111-2222-4333-8444-555555555555');
      var llamadasSunat = 0;

      final orchestrator = CajaCobroOrchestrator(
        obtenerUltimoRemoto: (_) async => 0,
        emitirComprobanteRemoto: ({
          required venta,
          required ventaIdSupabase,
          direccionCliente,
        }) async {
          llamadasSunat++;
          return const ResultadoEmisionSunat(
            estadoSunat: 'aceptado',
            provider: 'mock',
            sunatHash: 'HASH-NO-DEBERIA',
          );
        },
      );

      final venta = await orchestrator.procesarVenta(
        items: [crearItem()],
        totalCobrar: 11.80,
        operacionGravada: 10.00,
        igv: 1.80,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.00,
        vuelto: 8.20,
        tipo: TipoComprobante.factura,
        docCliente: '20539028121',
        nombreCliente: 'EMPRESA SAC',
        esAdminOverride: false,
      );

      expect(venta.synced, isTrue);
      expect(llamadasSunat, 0);
      expect(venta.hashCpb, isNull);
      expect(venta.estadoSunat, 'pendiente_aprobacion');
      expect(mockBackend.ultimaVentaInsertada?.estadoSunat, 'pendiente_aprobacion');
    });

    test('admin en Factura/Boleta SÍ emite a SUNAT directamente', () async {
      mockBackend.respuestaCustom = (true, '11111111-2222-4333-8444-555555555555');
      var llamadasSunat = 0;

      final orchestrator = CajaCobroOrchestrator(
        obtenerUltimoRemoto: (_) async => 0,
        emitirComprobanteRemoto: ({
          required venta,
          required ventaIdSupabase,
          direccionCliente,
        }) async {
          llamadasSunat++;
          return const ResultadoEmisionSunat(
            estadoSunat: 'aceptado',
            provider: 'mock',
            sunatHash: 'HASH-ADMIN-OK',
          );
        },
      );

      final venta = await orchestrator.procesarVenta(
        items: [crearItem()],
        totalCobrar: 11.80,
        operacionGravada: 10.00,
        igv: 1.80,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.00,
        vuelto: 8.20,
        tipo: TipoComprobante.factura,
        docCliente: '20539028121',
        nombreCliente: 'EMPRESA SAC',
        esAdminOverride: true,
      );

      expect(venta.synced, isTrue);
      expect(llamadasSunat, 1);
      expect(venta.hashCpb, 'HASH-ADMIN-OK');
      expect(venta.estadoSunat, isNull);
    });
  });
}
