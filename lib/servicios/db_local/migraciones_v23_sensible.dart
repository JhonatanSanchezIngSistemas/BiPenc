import 'package:sqflite/sqflite.dart';
import '../../utilidades/registro_app.dart';
import '../servicio_cifrado.dart';
import 'cifrado_db_local.dart';

/// Migración v23 para cifrado e índice ciego de cachés sensibles locales.
class MigracionesV23Sensible {
  final CifradoDbLocal _cifrado;

  /// Crea una instancia del migrador v23 con utilidades de cifrado inyectadas.
  const MigracionesV23Sensible({CifradoDbLocal cifrado = const CifradoDbLocal()})
      : _cifrado = cifrado;

  /// Migra `ventas_pendientes`, `document_cache` y `clientes_cache` al formato v23.
  Future<void> migrateSensitiveCachesV23(Database db) async {
    await _agregarColumnaDocumentoHash(db);
    final enc = await _cifrado.obtenerCifrador();
    await _migrarVentasPendientes(db, enc);
    await _migrarTablaCache(
      db,
      enc,
      tabla: 'document_cache',
      createSql: '''
        CREATE TABLE document_cache_v23 (
          numero TEXT PRIMARY KEY,
          tipo TEXT NOT NULL,
          nombre TEXT NOT NULL,
          direccion TEXT,
          cached_at INTEGER NOT NULL,
          expires_at INTEGER NOT NULL
        )
      ''',
      etiqueta: 'cache',
      mapRow: (row, numeroKey, nombreValue, direccionValue) => {
        'numero': numeroKey,
        'tipo': row['tipo'],
        'nombre': nombreValue,
        'direccion': direccionValue,
        'cached_at': row['cached_at'],
        'expires_at': row['expires_at'],
      },
    );
    await _migrarTablaCache(
      db,
      enc,
      tabla: 'clientes_cache',
      createSql: '''
        CREATE TABLE clientes_cache_v23 (
          numero TEXT PRIMARY KEY,
          nombre TEXT NOT NULL,
          direccion TEXT,
          tipo TEXT NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''',
      etiqueta: 'cliente',
      mapRow: (row, numeroKey, nombreValue, direccionValue) => {
        'numero': numeroKey,
        'nombre': nombreValue,
        'direccion': direccionValue,
        'tipo': row['tipo'],
        'updated_at': row['updated_at'],
      },
    );
  }

  Future<void> _agregarColumnaDocumentoHash(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE ventas_pendientes ADD COLUMN documento_cliente_hash TEXT',
      );
    } catch (e, st) {
      RegistroApp.debug(
        'Columna documento_cliente_hash ya existe en ventas_pendientes ($e)',
        tag: 'LOCAL_DB',
      );
      RegistroApp.warn(
        'Detalle error migración',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _migrarVentasPendientes(Database db, ServicioCifrado? enc) async {
    try {
      final ventas = await db.query(
        'ventas_pendientes',
        columns: ['id', 'documento_cliente', 'nombre_cliente'],
      );
      for (final row in ventas) {
        final updates = await _construirActualizacionVenta(row, enc);
        if (updates.isNotEmpty) {
          await db.update(
            'ventas_pendientes',
            updates,
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
    } catch (e, st) {
      RegistroApp.warn(
        'Error migrando ventas_pendientes v23',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<Map<String, Object?>> _construirActualizacionVenta(
    Map<String, Object?> row,
    ServicioCifrado? enc,
  ) async {
    final rawDoc = row['documento_cliente']?.toString() ?? '';
    final rawNombre = row['nombre_cliente']?.toString() ?? '';
    final updates = <String, Object?>{};

    if (rawDoc.isNotEmpty) {
      final docPlain = enc != null ? _descifrarDocumentoVenta(enc, rawDoc) : rawDoc;
      final hash = await _cifrado.blindIndexDocumento(docPlain);
      if (hash != null) updates['documento_cliente_hash'] = hash;
      if (enc != null && !rawDoc.startsWith(CifradoDbLocal.encPrefix)) {
        updates['documento_cliente'] = _cifrado.cifrarCampo(enc, docPlain);
      }
    }

    if (rawNombre.isNotEmpty &&
        enc != null &&
        !rawNombre.startsWith(CifradoDbLocal.encPrefix)) {
      final nombrePlain = _descifrarLegacy(
        enc,
        rawNombre,
        'No se pudo descifrar nombre cliente',
      );
      updates['nombre_cliente'] = _cifrado.cifrarCampo(enc, nombrePlain);
    }
    return updates;
  }

  String _descifrarDocumentoVenta(ServicioCifrado enc, String rawDoc) {
    if (rawDoc.startsWith(CifradoDbLocal.encPrefix)) {
      try {
        return _cifrado.descifrarCampo(enc, rawDoc);
      } catch (e, st) {
        RegistroApp.debug(
          'No se pudo descifrar documento (prefijo) ($e)',
          tag: 'LOCAL_DB',
        );
        RegistroApp.warn(
          'Detalle descifrado',
          tag: 'LOCAL_DB',
          error: e,
          stackTrace: st,
        );
        return rawDoc;
      }
    }
    return _descifrarLegacy(
      enc,
      rawDoc,
      'No se pudo descifrar documento (legacy)',
    );
  }

  String _descifrarLegacy(
    ServicioCifrado enc,
    String rawValue,
    String mensaje,
  ) {
    try {
      return enc.desencriptar(rawValue);
    } catch (e, st) {
      RegistroApp.debug('$mensaje ($e)', tag: 'LOCAL_DB');
      RegistroApp.warn(
        'Detalle descifrado',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
      return rawValue;
    }
  }

  String _recifrarCampoCache(
    ServicioCifrado? enc,
    String rawValue,
    String mensajeError,
  ) {
    if (enc == null ||
        rawValue.isEmpty ||
        rawValue.startsWith(CifradoDbLocal.encPrefix)) {
      return rawValue;
    }
    try {
      return _cifrado.cifrarCampo(enc, enc.desencriptar(rawValue));
    } catch (e, st) {
      RegistroApp.debug('$mensajeError ($e)', tag: 'LOCAL_DB');
      RegistroApp.warn(
        'Detalle descifrado',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
      return _cifrado.cifrarCampo(enc, rawValue);
    }
  }

  Future<void> _migrarTablaCache(
    Database db,
    ServicioCifrado? enc, {
    required String tabla,
    required String createSql,
    required String etiqueta,
    required Map<String, Object?> Function(
      Map<String, Object?> row,
      String numeroKey,
      String nombreValue,
      String? direccionValue,
    ) mapRow,
  }) async {
    final tablaTemp = '${tabla}_v23';
    final tablaLegacy = '${tabla}_legacy_v22';
    try {
      final rows = await db.query(tabla);
      await db.execute('DROP TABLE IF EXISTS $tablaTemp');
      await db.execute(createSql);
      for (final row in rows) {
        final numeroRaw = row['numero']?.toString() ?? '';
        final numeroKey = await _cifrado.blindIndexDocumento(numeroRaw) ?? numeroRaw;
        final nombreValue = _recifrarCampoCache(
          enc,
          row['nombre']?.toString() ?? '',
          'No se pudo descifrar nombre $etiqueta',
        );
        final direccionRaw = row['direccion']?.toString();
        final direccionValue = (direccionRaw?.isNotEmpty ?? false)
            ? _recifrarCampoCache(
                enc,
                direccionRaw!,
                'No se pudo descifrar direccion $etiqueta',
              )
            : direccionRaw;
        await db.insert(
          tablaTemp,
          mapRow(row, numeroKey, nombreValue, direccionValue),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await _renombrarSeguro(db, tabla, tablaLegacy, 'No se pudo renombrar $tabla');
      await _renombrarSeguro(
        db,
        tablaTemp,
        tabla,
        'No se pudo renombrar $tablaTemp',
      );
    } catch (e, st) {
      RegistroApp.warn(
        'Error migrando $tabla v23',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _renombrarSeguro(
    Database db,
    String origen,
    String destino,
    String mensaje,
  ) async {
    try {
      await db.execute('ALTER TABLE $origen RENAME TO $destino');
    } catch (e, st) {
      RegistroApp.debug('$mensaje ($e)', tag: 'LOCAL_DB');
      RegistroApp.warn(
        'Detalle migración',
        tag: 'LOCAL_DB',
        error: e,
        stackTrace: st,
      );
    }
  }
}
