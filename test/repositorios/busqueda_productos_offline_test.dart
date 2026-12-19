import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bipenc/servicios/db_local/migraciones_esquema_base.dart';
import 'package:bipenc/servicios/db_local/repositorio_productos_consulta.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('SQLite mantiene disponible la búsqueda del catálogo sin red', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    const schema = MigracionesEsquemaBase();
    await schema.createTables(db);

    await db.insert('productos_cache', {
      'id': 'OFFLINE-42',
      'sku': 'LAP-042',
      'nombre': 'Lapicero azul',
      'marca': 'BiPenc',
      'categoria': 'Escritura',
      'estado': 'VERIFICADO',
      'creado_at': DateTime.now().toIso8601String(),
      'stock_actual': 8,
    });
    await db.insert('presentaciones', {
      'id': 'unid',
      'producto_id': 'OFFLINE-42',
      'nombre': 'Unidad',
      'factor': 1,
      'precio': 2.5,
    });

    final repository = RepositorioProductosConsulta(() async => db);
    final results = await repository.buscarLocal('lapicero');

    expect(results, hasLength(1));
    expect(results.single.id, 'OFFLINE-42');
    expect(results.single.presentaciones.single.getPriceByType('NORMAL'), 2.5);
  });
}
