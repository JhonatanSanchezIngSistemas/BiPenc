import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'migraciones_db_local.dart';

/// Función proveedora de la conexión SQLite local para inyección en repositorios.
typedef ProveedorDbLocal = Future<Database> Function();

/// Administra la instancia singleton compartida de la base de datos SQLite local.
class DbLocalConexion {
  static Database? _db;

  DbLocalConexion._();

  /// Inicializa el factory FFI cuando la aplicación corre en escritorio.
  static void asegurarFactoryFfi() {
    if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  /// Devuelve la conexión SQLite singleton, inicializando migraciones al primer uso.
  static Future<Database> obtenerDatabase() async {
    if (_db == null) {
      asegurarFactoryFfi();
      final migraciones = MigracionesDbLocal(obtenerDatabase);
      _db = await migraciones.inicializar();
    }
    return _db!;
  }
}
