import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:bipenc/datos/modelos/perfil.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/gestor_sesion.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_cifrado.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_seguridad.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/servicios/servicio_supabase.dart';
import 'package:bipenc/servicios/supabase/servicio_empresa_remoto.dart';
import 'package:bipenc/utilidades/registro_app.dart';

import '../servicio_backend_mock_test.dart' as mock_backend;

final _uuidV4Regex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  caseSensitive: false,
);

/// Proveedor espía para verificar contratos de [ServicioBackend] y [GestorSesion].
class _SpyProveedorBackend extends mock_backend.MockProveedorBackend {
  double? igvRateResponse;
  bool? cajaEnabledResponse;
  bool? pinAdminResponse;
  Perfil? perfilResponse;
  List<Map<String, dynamic>> streamSeed = const [];

  int callsIgv = 0;
  int callsCaja = 0;
  int callsPinAdmin = 0;
  bool throwOnConfig = false;

  @override
  Future<double?> obtenerIgvRate() async {
    callsIgv++;
    if (throwOnConfig) throw Exception('Red caída');
    return igvRateResponse;
  }

  @override
  Future<bool?> obtenerCajaEnabled() async {
    callsCaja++;
    if (throwOnConfig) throw Exception('Red caída');
    return cajaEnabledResponse;
  }

  @override
  Future<SesionBackend?> obtenerSesionActual() async {
    if (perfilResponse != null) {
      return SesionBackend(id: perfilResponse!.id, email: 'test@bipenc.pe');
    }
    return null;
  }

  @override
  Future<bool?> verificarPinAdmin(String pin) async {
    callsPinAdmin++;
    return pinAdminResponse;
  }

  @override
  Future<Perfil?> obtenerPerfil() async => perfilResponse;

  @override
  Stream<List<Map<String, dynamic>>> streamProductos() =>
      Stream.value(streamSeed);
}

Producto _crearProductoDocena({String id = '74'}) {
  return Producto(
    id: id,
    skuCode: 'SKU-$id',
    nombre: 'Agenda Ejecutiva Test',
    marca: 'BiPenc',
    categoria: 'Agendas',
    presentaciones: [
      Presentacion(
        id: 'docena',
        skuCode: 'SKU-$id-DOC',
        name: 'Docena',
        conversionFactor: 12.0,
        prices: [PuntoPrecio(type: 'NORMAL', amount: 120.0)],
      ),
    ],
  );
}

SupabaseClient _buildMockSupabaseClient(
  Future<http.Response> Function(http.Request req) handler,
) {
  return SupabaseClient(
    'https://mock.supabase.co',
    'mock-anon-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient(handler),
  );
}

http.Response _jsonResponse(
  Object body, {
  required http.Request request,
  int status = 200,
}) {
  return http.Response(
    jsonEncode(body),
    status,
    request: request,
    headers: {'content-type': 'application/json'},
  );
}

Map<String, dynamic> _fakeSessionPayload(String userId) {
  return {
    'access_token': 'mock-access-token',
    'token_type': 'bearer',
    'expires_in': 3600,
    'refresh_token': 'mock-refresh-token',
    'user': {
      'id': userId,
      'aud': 'authenticated',
      'role': 'authenticated',
      'email': 'admin@bipenc.test',
      'app_metadata': <String, dynamic>{},
      'user_metadata': <String, dynamic>{},
      'created_at': '2026-12-07T00:00:00Z',
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _SpyProveedorBackend spyBackend;
  late Directory tempDbDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDbDir = Directory.systemTemp.createTempSync('bipenc_subtask66_');
    await databaseFactory.setDatabasesPath(tempDbDir.path);
  });

  tearDownAll(() async {
    await ServicioDbLocal.hardResetDatabase();
    if (tempDbDir.existsSync()) {
      tempDbDir.deleteSync(recursive: true);
    }
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await ServicioCifrado().purgarClaves();
    await ServicioSeguridad().init();
    ServicioSesion().limpiarSesion();
    spyBackend = _SpyProveedorBackend();
    ServicioBackend.usarProveedor(spyBackend);
    ServicioSupabase.clientOverride = null;
    await ServicioDbLocal.hardResetDatabase();
  });

  tearDown(() async {
    ServicioSesion().limpiarSesion();
    ServicioBackend.usarProveedor(ProveedorSupabase());
    ServicioSupabase.clientOverride = null;
    await ServicioDbLocal.hardResetDatabase();
  });

  group('1. Configuracion empresa_config y ProveedorCaja', () {
    test('defaults offline de obtenerIGVActual (0.18) y getCajaEnabled (false)',
        () async {
      spyBackend.igvRateResponse = null;
      spyBackend.cajaEnabledResponse = null;

      expect(await ServicioConfiguracion.obtenerIGVActual(), equals(0.18));
      expect(await ServicioConfiguracion.getCajaEnabled(), isFalse);
    });

    test('cachea igv_rate y caja_enabled hasta invalidarCache()', () async {
      spyBackend.igvRateResponse = 0.10;
      spyBackend.cajaEnabledResponse = true;

      expect(await ServicioConfiguracion.obtenerIGVActual(), equals(0.10));
      expect(await ServicioConfiguracion.getCajaEnabled(), isTrue);
      expect(spyBackend.callsIgv, equals(1));
      expect(spyBackend.callsCaja, equals(1));

      spyBackend.throwOnConfig = true;
      expect(await ServicioConfiguracion.obtenerIGVActual(), equals(0.10));
      expect(await ServicioConfiguracion.getCajaEnabled(), isTrue);
      expect(spyBackend.callsIgv, equals(1));
      expect(spyBackend.callsCaja, equals(1));

      await ServicioConfiguracion.invalidarCache();
      spyBackend.throwOnConfig = false;
      spyBackend.igvRateResponse = 0.18;
      spyBackend.cajaEnabledResponse = false;

      expect(await ServicioConfiguracion.obtenerIGVActual(), equals(0.18));
      expect(await ServicioConfiguracion.getCajaEnabled(), isFalse);
      expect(spyBackend.callsIgv, equals(2));
      expect(spyBackend.callsCaja, equals(2));
    });

    test('BusinessProfile fromJson/toJson protege caja_enabled e igv_rate',
        () async {
      final profileWithConfig = BusinessProfile.fromJson({
        'id': 1,
        'ruc': '20539028121',
        'razon_social': 'Exclusividades Jean Claudio E.I.R.L.',
        'caja_enabled': true,
        'igv_rate': 0.10,
      });

      expect(profileWithConfig.cajaEnabled, isTrue);
      expect(profileWithConfig.igvRate, equals(0.10));

      final serialized = profileWithConfig.toJson();
      expect(serialized.containsKey('caja_enabled'), isFalse);
      expect(serialized.containsKey('igv_rate'), isFalse);

      final defaultProfile = BusinessProfile.fromJson({
        'id': 1,
        'ruc': '20539028121',
        'razon_social': 'Empresa Test',
      });
      expect(defaultProfile.cajaEnabled, isFalse);
      expect(defaultProfile.igvRate, equals(0.18));

      await ServicioEmpresaSupabase.sincronizarLocal(profileWithConfig);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble('store_igv_rate'), equals(0.10));
      expect(prefs.getBool('empresa_caja_enabled'), isTrue);
    });

    test('ProveedorCaja mantiene cobroHabilitado=true aunque cajaEnabled=false',
        () async {
      final pos = ProveedorCaja(testMode: true);
      expect(pos.cajaEnabled, isFalse);
      expect(pos.cobroHabilitado, isTrue);

      final prod = _crearProductoDocena(id: '74');
      await pos.agregarProducto(prod, presentacion: prod.presentaciones.first);
      pos.setMontoRecibido(pos.totalCobrar);

      spyBackend.debeFallar = true;
      final venta = await pos.procesarVenta(tipo: TipoComprobante.notaVenta);

      expect(venta, isNotNull);
      expect(venta!.synced, isFalse);
      expect(venta.serie, equals('NV01'));
      expect(venta.correlativo, startsWith('NV01-'));
      expect(venta.idempotencyKey, matches(_uuidV4Regex));

      final pendientes = await ServicioDbLocal.obtenerVentasPendientes();
      expect(pendientes.length, equals(1));
      expect(pendientes.first['idempotency_key'], equals(venta.idempotencyKey));
    });
  });

  group('2. SQLite v25, Venta.fromDbLocal NV e ItemCarrito multi-unidad', () {
    test('SQLite v25 incluye columna idempotency_key en ventas_pendientes',
        () async {
      final db = await ServicioDbLocal.database;
      expect(await db.getVersion(), greaterThanOrEqualTo(25));

      final columns = await db.rawQuery('PRAGMA table_info(ventas_pendientes)');
      final colNames = columns.map((c) => c['name']?.toString()).toSet();
      expect(colNames, contains('idempotency_key'));
    });

    test('Venta.fromDbLocal parsea NV y NV01-... como notaVenta y serie NV01',
        () {
      final byCod = Venta.fromDbLocal({
        'tipo_comprobante_cod': 'NV',
        'correlativo': 'NV01-00015',
        'total': 50.0,
        'subtotal': 42.37,
        'igv': 7.63,
      });
      expect(byCod.tipoComprobante, equals(TipoComprobante.notaVenta));
      expect(byCod.serie, equals('NV01'));

      final byZeroZero = Venta.fromDbLocal({
        'tipo_comprobante': '00',
        'correlativo': 'NV01-00016',
        'total': 10.0,
      });
      expect(byZeroZero.tipoComprobante, equals(TipoComprobante.notaVenta));
      expect(byZeroZero.serie, equals('NV01'));

      final byCorrelativoOnly = Venta.fromDbLocal({
        'correlativo': 'NV01-00017',
        'total': 10.0,
      });
      expect(
        byCorrelativoOnly.tipoComprobante,
        equals(TipoComprobante.notaVenta),
      );
      expect(byCorrelativoOnly.serie, equals('NV01'));
    });

    test('roundtrip offline multi-unidad conversion_factor y precio_override',
        () async {
      final prod = _crearProductoDocena(id: '74');
      final item = ItemCarrito(
        producto: prod,
        presentacion: prod.presentaciones.first,
        cantidad: 2,
        manualPriceOverride: 108.0,
        manualPriceLocked: true,
        afectacionIgv: '10',
      );

      final itemJson = item.toJson();
      expect(itemJson['conversion_factor'], equals(12.0));
      expect(itemJson['precio_normal'], equals(120.0));
      expect(itemJson['precio_override'], equals(108.0));
      expect(itemJson['afectacion_igv'], equals('10'));

      final restoredJsonItem = ItemCarrito.fromJson(itemJson);
      expect(restoredJsonItem.presentacion.conversionFactor, equals(12.0));
      expect(restoredJsonItem.unidadesTotales, equals(24));

      const customKey = '11111111-2222-4333-8444-555555555555';
      final saved = await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [item],
        total: 216.0,
        subtotal: 183.05,
        igv: 32.95,
        aliasVendedor: 'CAJERO1',
        tipoComprobante: TipoComprobante.notaVenta,
        idempotencyKey: customKey,
      );
      expect(saved.correlativo, startsWith('NV01-'));

      final rows = await ServicioDbLocal.obtenerVentasPendientes();
      expect(rows.length, equals(1));
      expect(rows.first['idempotency_key'], equals(customKey));

      final ventaRestaurada = Venta.fromDbLocal(rows.first);
      expect(ventaRestaurada.idempotencyKey, equals(customKey));
      expect(ventaRestaurada.tipoComprobante, equals(TipoComprobante.notaVenta));
      expect(ventaRestaurada.serie, equals('NV01'));
      expect(ventaRestaurada.items.length, equals(1));

      final restoredItem = ventaRestaurada.items.first;
      expect(restoredItem.presentacion.conversionFactor, equals(12.0));
      expect(restoredItem.presentacion.getPriceByType('NORMAL'), equals(120.0));
      expect(restoredItem.manualPriceOverride, equals(108.0));
      expect(restoredItem.manualPriceLocked, isTrue);
      expect(restoredItem.afectacionIgv, equals('10'));
      expect(restoredItem.unidadesTotales, equals(24));
    });

    test('guardarVentaPendienteAtomica genera idempotency_key UUID v4 por defecto',
        () async {
      final prod = _crearProductoDocena(id: '75');
      await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [ItemCarrito(producto: prod, presentacion: prod.presentaciones.first)],
        total: 120.0,
        subtotal: 101.69,
        igv: 18.31,
        aliasVendedor: 'CAJERO1',
      );

      final rows = await ServicioDbLocal.obtenerVentasPendientes();
      expect(rows.length, equals(1));
      expect(rows.first['idempotency_key']?.toString(), matches(_uuidV4Regex));
    });
  });

  group('3. registrar_venta_v2 waterfall payload y fallback offline', () {
    test('envia sunat_tipo_cod NV, int.tryParse en producto_id y p_pagos valido',
        () async {
      Map<String, dynamic>? capturedRpcBody;
      final client = _buildMockSupabaseClient((req) async {
        if (req.url.path.endsWith('/rest/v1/perfiles')) {
          return _jsonResponse([], request: req);
        }
        if (req.url.path.endsWith('/rest/v1/rpc/registrar_venta_v2')) {
          capturedRpcBody = jsonDecode(req.body) as Map<String, dynamic>;
          return _jsonResponse({
            'venta_id': 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
            'estado_sync': 'sincronizado',
            'ok': true,
          }, request: req);
        }
        return _jsonResponse(
          {'error': 'Unexpected ${req.url}'},
          request: req,
          status: 404,
        );
      });
      addTearDown(client.dispose);
      ServicioSupabase.clientOverride = client;

      final prodMock = mock_backend.MockProveedorBackend.productoMock(
        id: 'MOCK001',
        precio: 15.0,
      );
      final prodReal = _crearProductoDocena(id: '74');
      const key = '22222222-3333-4444-8555-666666666666';

      final venta = Venta(
        id: 'NV01-00001',
        correlativo: 'NV01-00001',
        serie: 'NV01',
        fecha: DateTime(2026, 12, 7, 15, 0),
        tipoComprobante: TipoComprobante.notaVenta,
        documentoCliente: '00000000',
        operacionGravada: 93.22,
        igv: 16.78,
        total: 110.0,
        metodoPago: MetodoPago.yapePlin,
        montoRecibido: 110.0,
        vuelto: 0.0,
        idempotencyKey: key,
        items: [
          ItemCarrito(
            producto: prodMock,
            presentacion: prodMock.presentaciones.first,
            cantidad: 1,
          ),
          ItemCarrito(
            producto: prodReal,
            presentacion: prodReal.presentaciones.first,
            cantidad: 1,
            manualPriceOverride: 95.0,
            manualPriceLocked: true,
            afectacionIgv: '10',
          ),
        ],
      );

      final (ok, docId) = await ServicioSupabase.insertarVentaWaterfall(venta);
      expect(ok, isTrue);
      expect(docId, equals('aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee'));
      expect(capturedRpcBody, isNotNull);
      expect(capturedRpcBody!['p_idempotency_key'], equals(key));
      expect(capturedRpcBody!['p_permitir_sin_stock'], isTrue);

      final pVenta = capturedRpcBody!['p_venta'] as Map<String, dynamic>;
      expect(pVenta['sunat_tipo_cod'], equals('NV'));
      expect(pVenta['tipo_comprobante_cod'], equals('NV'));
      expect(pVenta['serie'], equals('NV01'));

      final pItems = capturedRpcBody!['p_items'] as List<dynamic>;
      expect(pItems.length, equals(2));
      expect((pItems[0] as Map<String, dynamic>)['producto_id'], isNull);

      final itemReal = pItems[1] as Map<String, dynamic>;
      expect(itemReal['producto_id'], equals(74));
      expect(itemReal['factor_conversion'], equals(12.0));
      expect(itemReal['precio_lista'], equals(120.0));
      expect(itemReal['precio_override'], equals(95.0));
      expect(itemReal['afectacion_igv'], equals('10'));

      final pPagos = capturedRpcBody!['p_pagos'] as List<dynamic>;
      expect(pPagos.length, equals(1));
      expect((pPagos.first as Map<String, dynamic>)['monto'], equals(110.0));
    });

    test('emite registro [VENTA_SIN_STOCK] al vender ítems sin stock suficiente',
        () async {
      await RegistroApp.limpiarLogs();
      final client = _buildMockSupabaseClient((req) async {
        if (req.url.path.endsWith('/rest/v1/perfiles')) {
          return _jsonResponse([], request: req);
        }
        if (req.url.path.endsWith('/rest/v1/rpc/registrar_venta_v2')) {
          return _jsonResponse(
            {'venta_id': '11111111-2222-4333-8444-555555555555'},
            request: req,
          );
        }
        return _jsonResponse({}, status: 404, request: req);
      });
      addTearDown(client.dispose);
      ServicioSupabase.clientOverride = client;

      final prodSinStock = _crearProductoDocena(id: '88').copyWith(
        nombre: 'Cuaderno Sin Stock',
        stockActual: 0,
      );
      final venta = Venta(
        id: 'B001-00099',
        correlativo: 'B001-00099',
        serie: 'B001',
        fecha: DateTime(2026, 12, 7, 16, 0),
        tipoComprobante: TipoComprobante.boleta,
        documentoCliente: '00000000',
        operacionGravada: 101.69,
        igv: 18.31,
        total: 120.0,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 120.0,
        vuelto: 0.0,
        idempotencyKey: '33333333-4444-4555-8666-777777777777',
        items: [
          ItemCarrito(
            producto: prodSinStock,
            presentacion: prodSinStock.presentaciones.first,
            cantidad: 1,
          ),
        ],
      );

      final (ok, docId) = await ServicioSupabase.insertarVentaWaterfall(venta);
      expect(ok, isTrue);
      expect(docId, equals('11111111-2222-4333-8444-555555555555'));

      final logsSinStock = RegistroApp.obtenerLogs()
          .where((l) => l.contains('[VENTA_SIN_STOCK]'))
          .toList();
      expect(logsSinStock, isNotEmpty);
      expect(logsSinStock.first, contains('venta_id=11111111-2222-4333-8444-555555555555'));
      expect(logsSinStock.first, contains('correlativo=B001-00099'));
      expect(logsSinStock.first, contains('producto_id=88'));
      expect(logsSinStock.first, contains('nombre="Cuaderno Sin Stock"'));
      expect(logsSinStock.first, contains('cantidad=1'));
    });

    test('envia p_pagos vacio cuando total <= 0 y preserva cola ante red caída',
        () async {
      Map<String, dynamic>? capturedZeroBody;
      final clientZero = _buildMockSupabaseClient((req) async {
        if (req.url.path.endsWith('/rest/v1/perfiles')) {
          return _jsonResponse([], request: req);
        }
        if (req.url.path.endsWith('/rest/v1/rpc/registrar_venta_v2')) {
          capturedZeroBody = jsonDecode(req.body) as Map<String, dynamic>;
          return _jsonResponse({
            'venta_id': 'bbbbbbbb-cccc-4ddd-8eee-ffffffffffff',
            'estado_sync': 'sincronizado',
            'ok': true,
          }, request: req);
        }
        return _jsonResponse({}, request: req, status: 404);
      });
      addTearDown(clientZero.dispose);
      ServicioSupabase.clientOverride = clientZero;

      final ventaCero = Venta(
        id: 'NV01-00002',
        correlativo: 'NV01-00002',
        serie: 'NV01',
        fecha: DateTime(2026, 12, 7, 15, 5),
        tipoComprobante: TipoComprobante.notaVenta,
        documentoCliente: '00000000',
        operacionGravada: 0.0,
        igv: 0.0,
        total: 0.0,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 0.0,
        vuelto: 0.0,
        items: const [],
      );

      final (okZero, _) =
          await ServicioSupabase.insertarVentaWaterfall(ventaCero);
      expect(okZero, isTrue);
      expect(capturedZeroBody!['p_pagos'], isEmpty);

      final prod = _crearProductoDocena(id: '74');
      await ServicioDbLocal.guardarVentaPendienteAtomica(
        items: [ItemCarrito(producto: prod, presentacion: prod.presentaciones.first)],
        total: 120.0,
        subtotal: 101.69,
        igv: 18.31,
        aliasVendedor: 'CAJERO1',
        tipoComprobante: TipoComprobante.notaVenta,
      );

      final clientOffline = _buildMockSupabaseClient((_) async {
        throw const SocketException('Sin conexión');
      });
      addTearDown(clientOffline.dispose);
      ServicioSupabase.clientOverride = clientOffline;

      final pendientesAntes = await ServicioDbLocal.obtenerVentasPendientes();
      final ventaOffline = Venta.fromDbLocal(pendientesAntes.first);
      final (okOffline, docIdOffline) =
          await ServicioSupabase.insertarVentaWaterfall(ventaOffline);

      expect(okOffline, isFalse);
      expect(docIdOffline, isNull);
      final pendientesDespues = await ServicioDbLocal.obtenerVentasPendientes();
      expect(pendientesDespues.length, equals(1));
      expect(pendientesDespues.first['sincronizado'], equals(0));
    });
  });

  group('4. PIN verification contracts (Admin y No-Admin BCrypt)', () {
    test('ServicioSeguridad soporta PIN 4-6 digitos y storage por usuario',
        () async {
      final sec = ServicioSeguridad();
      final hash4 = sec.hashearPin('5678');
      final hash6 = sec.hashearPin('567890');

      expect(await sec.validarPin('5678', hash4), isTrue);
      expect(await sec.validarPin('567890', hash6), isTrue);
      expect(await sec.validarPin('9999', hash4), isFalse);
      expect(() => sec.hashearPin('123'), throwsArgumentError);
      expect(() => sec.hashearPin('1234567'), throwsArgumentError);

      expect(await sec.tienePinUsuarioLocal('u-staff-1'), isFalse);
      expect(await sec.guardarPinUsuarioLocal('u-staff-1', '456789'), isTrue);
      expect(await sec.tienePinUsuarioLocal('u-staff-1'), isTrue);
      expect(
        await sec.validarPinUsuarioLocal('u-staff-1', '456789'),
        isTrue,
      );
      expect(
        await sec.validarPinUsuarioLocal('u-staff-1', '000000'),
        isFalse,
      );

      const storage = FlutterSecureStorage();
      final stored = await storage.read(key: 'user_pin_hash_u-staff-1');
      expect(stored, isNotNull);
      expect(stored, startsWith(r'$2'));
      expect(stored, isNot(equals('456789')));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('perfil_pin_acceso_cifrado'), isFalse);
    });

    test('ADMIN: true sincroniza BCrypt, false rechaza sin bypass, null fallback',
        () async {
      ServicioSesion().establecerPerfilLocalAdmin();
      final gestor = GestorSesion();
      addTearDown(gestor.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      spyBackend.pinAdminResponse = false;
      expect(await gestor.desbloquearConPin('654321'), isFalse);
      expect(spyBackend.callsPinAdmin, equals(1));
      expect(
        await ServicioSeguridad().validarAccesoAdministrador('654321'),
        isFalse,
      );

      spyBackend.pinAdminResponse = true;
      expect(await gestor.desbloquearConPin('654321'), isTrue);
      expect(gestor.bloqueado, isFalse);
      expect(spyBackend.callsPinAdmin, equals(2));
      expect(
        await ServicioSeguridad().validarAccesoAdministrador('654321'),
        isTrue,
      );

      spyBackend.pinAdminResponse = null;
      expect(await gestor.desbloquearConPin('654321'), isTrue);
      expect(await gestor.desbloquearConPin('999999'), isFalse);
      expect(spyBackend.callsPinAdmin, equals(4));
    });

    test('No-Admin: enrola y valida user_pin_hash sin verificarPinAdmin ni prefs',
        () async {
      SharedPreferences.setMockInitialValues({
        'perfil_pin_acceso_cifrado': 'legacy-plain-pin',
      });
      spyBackend.perfilResponse = const Perfil(
        id: 'ventas-u1',
        nombre: 'Ana',
        apellido: 'Lopez',
        alias: 'VENTAS1',
        rol: 'VENTAS',
        estado: 'ACTIVO',
      );

      final perfil = await ServicioSesion().obtenerPerfil(forceRefresh: true);
      expect(perfil, isNotNull);
      expect(ServicioSesion().rol, equals(RolesApp.ventas));
      expect(perfil!.toMap().containsKey('pin_acceso'), isFalse);

      final prefsAfterLoad = await SharedPreferences.getInstance();
      expect(prefsAfterLoad.containsKey('perfil_pin_acceso_cifrado'), isFalse);

      final gestor = GestorSesion();
      addTearDown(gestor.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      spyBackend.pinAdminResponse = false;
      expect(await gestor.desbloquearConPin('456789'), isTrue);
      expect(spyBackend.callsPinAdmin, equals(0));
      expect(
        await ServicioSeguridad().tienePinUsuarioLocal('ventas-u1'),
        isTrue,
      );
      expect(
        await ServicioSeguridad().validarAccesoAdministrador('456789'),
        isFalse,
      );

      expect(await gestor.desbloquearConPin('000000'), isFalse);
      expect(await gestor.desbloquearConPin('456789'), isTrue);
      expect(spyBackend.callsPinAdmin, equals(0));
    });
  });

  group('5. ServicioBackend, MockProveedorBackend y ServicioSupabase contract',
      () {
    test('ServicioBackend y MockProveedorBackend exponen nuevos contratos',
        () async {
      final baseMock = mock_backend.MockProveedorBackend();
      ServicioBackend.usarProveedor(baseMock);

      await expectLater(ServicioBackend.obtenerCajaEnabled(), completion(isA<bool?>()));
      await expectLater(
        ServicioBackend.verificarPinAdmin('654321'),
        completion(isA<bool?>()),
      );
      expect(await ServicioBackend.streamProductos().first, isEmpty);

      ServicioBackend.usarProveedor(spyBackend);
      spyBackend.cajaEnabledResponse = true;
      spyBackend.pinAdminResponse = true;
      spyBackend.streamSeed = [
        {'id': 74, 'nombre': 'Producto Test'},
      ];

      expect(await ServicioBackend.obtenerCajaEnabled(), isTrue);
      expect(await ServicioBackend.verificarPinAdmin('654321'), isTrue);
      final streamed = await ServicioBackend.streamProductos().first;
      expect(streamed.length, equals(1));
      expect(streamed.first['id'], equals(74));
    });

    test('ProveedorSupabase y ServicioSupabase consultan empresa_config y verificar_pin_admin',
        () async {
      final requests = <String>[];
      final client = _buildMockSupabaseClient((req) async {
        requests.add('${req.method} ${req.url.path}');
        if (req.url.path.endsWith('/auth/v1/token')) {
          return _jsonResponse(_fakeSessionPayload('admin-uuid-1'), request: req);
        }
        if (req.url.path.endsWith('/rest/v1/empresa_config')) {
          return _jsonResponse([
            {'igv_rate': 0.10, 'caja_enabled': true},
          ], request: req);
        }
        if (req.url.path.endsWith('/rest/v1/rpc/verificar_pin_admin')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return _jsonResponse(body['p_pin'] == '654321', request: req);
        }
        return _jsonResponse({}, request: req, status: 404);
      });
      addTearDown(client.dispose);
      ServicioSupabase.clientOverride = client;
      ServicioBackend.usarProveedor(ProveedorSupabase());

      expect(await ServicioBackend.obtenerIgvRate(), equals(0.10));
      expect(await ServicioBackend.obtenerCajaEnabled(), isTrue);
      expect(
        requests.where((r) => r.contains('empresa_config')).length,
        equals(2),
      );

      expect(await ServicioBackend.verificarPinAdmin('654321'), isNull);

      await client.auth.signInWithPassword(
        email: 'admin@bipenc.test',
        password: 'pw-ignored-by-mock',
      );
      expect(await ServicioBackend.verificarPinAdmin('654321'), isTrue);
      expect(await ServicioBackend.verificarPinAdmin('000000'), isFalse);
    });
  });
}
