import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(ServicioDbLocal.hardResetDatabase);

  test('serie nueva reemplaza la configuración activa sin reutilizar la vieja',
      () async {
    await ServicioDbLocal.setCorrelativoManual(
      tipoDoc: '03',
      serie: 'B001',
      ultimoNumero: 22,
    );
    await ServicioDbLocal.setCorrelativoManual(
      tipoDoc: '03',
      serie: 'B002',
      ultimoNumero: 0,
    );

    final configs = await ServicioDbLocal.getAllCorrelativos();
    expect(configs, hasLength(1));
    expect(configs.single['serie'], 'B002');
    expect(configs.single['ultimo_numero'], 0);
  });

  test('sincroniza la Nota de Venta remota NV al tipo local 00', () async {
    await ServicioDbLocal.syncCorrelativosDesdeSupabase([
      {'tipo_documento': 'NV', 'serie': 'NV02', 'ultimo_numero': 5},
    ]);

    final config = await ServicioDbLocal.getCorrelativoConfig(tipoDoc: '00');

    expect(config?['serie'], 'NV02');
    expect(config?['ultimo_numero'], 5);
  });
}
