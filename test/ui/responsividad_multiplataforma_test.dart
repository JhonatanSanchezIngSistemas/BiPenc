import 'package:bipenc/base/tema.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/modulos/caja/pantalla_caja.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/modulos/inicio/pantalla_inicio.dart';
import 'package:bipenc/modulos/reportes/pantalla_boletas.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/ui/comun/adaptabilidad.dart';
import 'package:bipenc/ui/comun/avisos_ui.dart';
import 'package:bipenc/utilidades/formato_moneda.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const List<({String nombre, Size tamano})> _resoluciones = [
  (nombre: 'movil_360x800', tamano: Size(360, 800)),
  (nombre: 'tablet_768x1024', tamano: Size(768, 1024)),
  (nombre: 'laptop_1280x800', tamano: Size(1280, 800)),
];

Future<void> _sembrarVentaDemo() async {
  final producto = Producto(
    id: 'SKU-RESP-1',
    skuCode: 'SKU-RESP-1',
    nombre: 'Cuaderno A4 Cuadriculado Premium 100 Hojas',
    presentaciones: [
      Presentacion(
        id: 'unid',
        skuCode: 'SKU-RESP-1',
        name: 'Unidad',
        conversionFactor: 1,
        prices: [PuntoPrecio(type: 'NORMAL', amount: 12.5)],
      ),
    ],
  );
  final item = ItemCarrito(
    producto: producto,
    presentacion: producto.presentaciones.first,
    cantidad: 3,
  );
  await ServicioDbLocal.guardarVentaPendienteAtomica(
    items: [item],
    total: 37.5,
    subtotal: 31.78,
    igv: 5.72,
    aliasVendedor: 'VENDEDOR_TEST',
    correlativo: 'B001-RESP-0001',
    metodoPago: 'EFECTIVO',
    estaSincronizado: false,
  );
}

Future<List<String>> _renderizarSinOverflow(
  WidgetTester tester, {
  required Size tamano,
  required ThemeData tema,
  required Widget child,
  bool usarPumpFijo = false,
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final overflows = <String>[];
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final msg = details.exceptionAsString();
    if (msg.contains('overflowed') || msg.contains('RenderFlex')) {
      final ubicacion = details.informationCollector?.call()
              .map((n) => n.toDescription())
              .where((d) => d.contains('file://') || d.contains('Row') || d.contains('Column') || d.contains('Flex'))
              .take(4)
              .join(' | ') ??
          '';
      overflows.add(ubicacion.isEmpty ? msg : '$msg [$ubicacion]');
      return;
    }
    originalOnError?.call(details);
  };

  try {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ServicioSesion>.value(
            value: ServicioSesion(),
          ),
          ChangeNotifierProvider<ProveedorCaja>(
            create: (_) => ProveedorCaja(testMode: true),
          ),
        ],
        child: MaterialApp(
          theme: tema,
          home: child,
        ),
      ),
    );
    if (usarPumpFijo) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump(const Duration(seconds: 11));
    } else {
      await tester.pumpAndSettle();
    }
  } finally {
    FlutterError.onError = originalOnError;
  }

  return overflows;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => ['wifi'],
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (_) async => null,
    );
  });

  setUp(() async {
    await ServicioDbLocal.hardResetDatabase();
    await _sembrarVentaDemo();
  });

  group('FormatoMoneda', () {
    test('formatea soles y numeros con separador de miles y dos decimales', () {
      expect(FormatoMoneda.numero(0), '0.00');
      expect(FormatoMoneda.numero(12.5), '12.50');
      expect(FormatoMoneda.numero(1234.56), '1,234.56');
      expect(FormatoMoneda.soles(0), 'S/ 0.00');
      expect(FormatoMoneda.soles(1234.5), 'S/ 1,234.50');
      expect(FormatoMoneda.soles(-12.5), '-S/ 12.50');
      expect(FormatoMoneda.soles(-0.004), 'S/ 0.00');
      expect(FormatoMoneda.soles(double.nan), 'S/ 0.00');
      expect(FormatoMoneda.numero(double.infinity), '0.00');
    });

    test('estiloTabular agrega tnum sin duplicarlo y preserva estilo base', () {
      const base = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
      final tabular = FormatoMoneda.estiloTabular(base);
      final repetido = FormatoMoneda.estiloTabular(tabular);

      expect(tabular.fontSize, 16);
      expect(tabular.fontWeight, FontWeight.w600);
      expect(
        tabular.fontFeatures?.where((f) => f.feature == 'tnum').length,
        1,
      );
      expect(
        repetido.fontFeatures?.where((f) => f.feature == 'tnum').length,
        1,
      );
      expect(
        FormatoMoneda.estiloTabular().fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });
  });

  group('Adaptabilidad constantes y helpers', () {
    test('clasifica movil, tablet, laptop y splitPos con los cortes oficiales',
        () {
      expect(Adaptabilidad.movilMax, 599.0);
      expect(Adaptabilidad.splitPosMin, 800.0);
      expect(Adaptabilidad.tabletMax, 1023.0);
      expect(Adaptabilidad.laptopMin, 1024.0);

      expect(Adaptabilidad.esMovil(360), isTrue);
      expect(Adaptabilidad.esMovil(599), isTrue);
      expect(Adaptabilidad.esMovil(600), isFalse);

      expect(Adaptabilidad.esTablet(600), isTrue);
      expect(Adaptabilidad.esTablet(768), isTrue);
      expect(Adaptabilidad.esTablet(1023), isTrue);
      expect(Adaptabilidad.esTablet(1024), isFalse);

      expect(Adaptabilidad.esLaptop(1023), isFalse);
      expect(Adaptabilidad.esLaptop(1024), isTrue);
      expect(Adaptabilidad.esLaptop(1280), isTrue);

      expect(Adaptabilidad.esSplitPos(799), isFalse);
      expect(Adaptabilidad.esSplitPos(800), isTrue);
      expect(Adaptabilidad.esSplitPos(1280), isTrue);
    });
  });

  group('AvisosUi, DialogosUi y HojaInferiorUi', () {
    testWidgets('muestra snackbar, dialogo y hoja inferior en Dark Mode',
        (tester) async {
      bool? confirmado;
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => AvisosUi.exito(context, 'Guardado ok'),
                    child: const Text('AVISO'),
                  ),
                  TextButton(
                    onPressed: () async {
                      confirmado = await DialogosUi.confirmar(
                        context,
                        titulo: 'Anular',
                        mensaje: 'Seguro?',
                        esDestructivo: true,
                      );
                    },
                    child: const Text('DIALOGO'),
                  ),
                  TextButton(
                    onPressed: () => HojaInferiorUi.mostrar<void>(
                      context,
                      titulo: 'Opciones',
                      builder: (_) => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Contenido hoja'),
                      ),
                    ),
                    child: const Text('HOJA'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('AVISO'));
      await tester.pumpAndSettle();
      expect(find.text('Guardado ok'), findsOneWidget);

      await tester.tap(find.text('DIALOGO'));
      await tester.pumpAndSettle();
      expect(find.text('Anular'), findsOneWidget);
      await tester.tap(find.text('Confirmar'));
      await tester.pumpAndSettle();
      expect(confirmado, isTrue);

      await tester.tap(find.text('HOJA'));
      await tester.pumpAndSettle();
      expect(find.text('Opciones'), findsOneWidget);
      expect(find.text('Contenido hoja'), findsOneWidget);
    });
  });

  for (final modo in [
    (nombre: 'Light', tema: TemaApp.lightTheme),
    (nombre: 'Dark', tema: TemaApp.darkTheme),
  ]) {
    group('Responsividad sin overflow (${modo.nombre})', () {
      for (final res in _resoluciones) {
        testWidgets('PantallaInicio en ${res.nombre}', (tester) async {
          final overflows = await _renderizarSinOverflow(
            tester,
            tamano: res.tamano,
            tema: modo.tema,
            child: const PantallaInicio(),
            usarPumpFijo: true,
          );
          ServicioImpresion().detenerWatchdog();
          expect(
            overflows,
            isEmpty,
            reason:
                'Overflow en PantallaInicio (${modo.nombre}, ${res.nombre}): $overflows',
          );
        });

        testWidgets('PantallaCaja en ${res.nombre}', (tester) async {
          final overflows = await _renderizarSinOverflow(
            tester,
            tamano: res.tamano,
            tema: modo.tema,
            child: const PantallaCaja(),
          );
          expect(
            overflows,
            isEmpty,
            reason:
                'Overflow en PantallaCaja (${modo.nombre}, ${res.nombre}): $overflows',
          );
        });

        testWidgets('PantallaBoletas en ${res.nombre}', (tester) async {
          final overflows = await _renderizarSinOverflow(
            tester,
            tamano: res.tamano,
            tema: modo.tema,
            child: const PantallaBoletas(),
            usarPumpFijo: true,
          );
          expect(
            overflows,
            isEmpty,
            reason:
                'Overflow en PantallaBoletas (${modo.nombre}, ${res.nombre}): $overflows',
          );
        });
      }
    });
  }
}
