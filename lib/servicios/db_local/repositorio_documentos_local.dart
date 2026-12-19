import 'package:sqflite/sqflite.dart';
import '../../utilidades/registro_app.dart';
import '../servicio_cifrado.dart';
import 'cifrado_db_local.dart';
import 'db_local_conexion.dart';

/// Repositorio local para cachés cifrados de clientes y documentos DNI/RUC.
class RepositorioDocumentosLocal {
  final ProveedorDbLocal _obtenerDb;
  final CifradoDbLocal _cifrado;

  /// Crea el repositorio recibiendo el proveedor SQLite y el cifrador opcional.
  const RepositorioDocumentosLocal(
    this._obtenerDb, {
    CifradoDbLocal cifrado = const CifradoDbLocal(),
  }) : _cifrado = cifrado;

  /// Inserta o actualiza en caché los datos cifrados de un cliente.
  Future<void> upsertClienteCache({
    required String numero,
    required String nombre,
    String? direccion,
    required String tipo,
  }) async {
    final db = await _obtenerDb();
    final enc = await _cifrado.obtenerCifrador();
    final numeroKey = await _cifrado.blindIndexDocumento(numero) ?? numero;
    final nombreValue = enc != null && nombre.isNotEmpty
        ? _cifrado.cifrarCampo(enc, nombre)
        : nombre;
    final direccionValue = enc != null && (direccion?.isNotEmpty ?? false)
        ? _cifrado.cifrarCampo(enc, direccion!)
        : direccion;
    await db.insert(
      'clientes_cache',
      {
        'numero': numeroKey,
        'nombre': nombreValue,
        'direccion': direccionValue,
        'tipo': tipo,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Recupera y descifra un documento desde `document_cache` por blind index o texto.
  Future<Map<String, dynamic>?> getCachedDocument(String numero) async {
    final db = await _obtenerDb();
    final enc = await _cifrado.obtenerCifrador();
    final numeroKey = await _cifrado.blindIndexDocumento(numero) ?? numero;
    var rows = await db.query(
      'document_cache',
      where: 'numero = ?',
      whereArgs: [numeroKey],
      limit: 1,
    );
    if (rows.isEmpty && numeroKey != numero) {
      rows = await db.query(
        'document_cache',
        where: 'numero = ?',
        whereArgs: [numero],
        limit: 1,
      );
    }
    if (rows.isEmpty) return null;
    final row = Map<String, dynamic>.from(rows.first);
    if (enc == null) return row;
    _descifrarCampoSiAplica(row, 'nombre', enc);
    _descifrarCampoSiAplica(row, 'direccion', enc);
    return row;
  }

  void _descifrarCampoSiAplica(
    Map<String, dynamic> row,
    String campo,
    ServicioCifrado enc,
  ) {
    final valor = row[campo] as String?;
    if (valor == null) return;
    if (valor.startsWith(CifradoDbLocal.encPrefix)) {
      try {
        row[campo] = _cifrado.descifrarCampo(enc, valor);
      } catch (e, st) {
        RegistroApp.debug(
          'No se pudo descifrar $campo cache ($e)',
          tag: 'LOCAL_DB',
        );
        RegistroApp.warn(
          'Detalle descifrado',
          tag: 'LOCAL_DB',
          error: e,
          stackTrace: st,
        );
      }
      return;
    }
    if (valor.contains('.')) {
      try {
        row[campo] = enc.desencriptar(valor);
      } catch (e, st) {
        RegistroApp.debug(
          'No se pudo descifrar $campo cache legacy ($e)',
          tag: 'LOCAL_DB',
        );
        RegistroApp.warn(
          'Detalle descifrado',
          tag: 'LOCAL_DB',
          error: e,
          stackTrace: st,
        );
      }
    }
  }

  /// Guarda en `document_cache` un documento cifrado con fecha de expiración.
  Future<void> saveDocumentCache({
    required String numero,
    required String tipo,
    required String nombre,
    String? direccion,
    required DateTime expiresAt,
  }) async {
    final db = await _obtenerDb();
    final enc = await _cifrado.obtenerCifrador();
    final numeroKey = await _cifrado.blindIndexDocumento(numero) ?? numero;
    final nombreValue = enc != null && nombre.isNotEmpty
        ? _cifrado.cifrarCampo(enc, nombre)
        : nombre;
    final direccionValue = enc != null && (direccion?.isNotEmpty ?? false)
        ? _cifrado.cifrarCampo(enc, direccion!)
        : direccion;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      'document_cache',
      {
        'numero': numeroKey,
        'tipo': tipo,
        'nombre': nombreValue,
        'direccion': direccionValue,
        'cached_at': nowMs,
        'expires_at': expiresAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Elimina de `document_cache` los registros cuya expiración ya venció.
  Future<void> purgeExpiredDocuments() async {
    final db = await _obtenerDb();
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.delete('document_cache', where: 'expires_at < ?', whereArgs: [now]);
  }
}
