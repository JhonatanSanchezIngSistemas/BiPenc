import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../datos/modelos/venta.dart';
import 'db_local_conexion.dart';

/// Operaciones locales de anulación y control transaccional de correlativos.
class RepositorioVentasOperaciones {
  final ProveedorDbLocal _obtenerDb;

  /// Crea el repositorio de operaciones recibiendo el proveedor SQLite.
  const RepositorioVentasOperaciones(this._obtenerDb);

  /// Anula una venta local, registra movimientos y encola sincronización si aplica.
  Future<bool> anularVentaLocal({
    required int ventaId,
    required String motivo,
    required String aliasUsuario,
  }) async {
    final db = await _obtenerDb();
    return db.transaction((txn) async {
      final venta = await txn.query(
        'ventas_pendientes',
        where: 'id = ?',
        whereArgs: [ventaId],
        limit: 1,
      );
      if (venta.isEmpty) return false;
      final row = venta.first;
      if ((row['anulado'] ?? 0) == 1) return true;

      final ts = DateTime.now().toIso8601String();
      await txn.update(
        'ventas_pendientes',
        {
          'anulado': 1,
          'anulado_motivo': motivo,
          'anulado_at': ts,
          'anulado_por': aliasUsuario,
          'estado': 'ANULADO',
        },
        where: 'id = ?',
        whereArgs: [ventaId],
      );

      await _registrarMovimientosAnulacion(txn, ventaId);
      await _gestionarSyncAnulacion(
        txn,
        ventaId: ventaId,
        row: row,
        motivo: motivo,
        aliasUsuario: aliasUsuario,
        ts: ts,
      );
      return true;
    });
  }

  Future<void> _registrarMovimientosAnulacion(
    DatabaseExecutor txn,
    int ventaId,
  ) async {
    final items = await txn.query(
      'venta_items',
      columns: ['producto_id', 'cantidad'],
      where: 'venta_id = ?',
      whereArgs: [ventaId],
    );
    final tsMov = DateTime.now().toIso8601String();
    for (final it in items) {
      await txn.insert('movimientos_inventario', {
        'venta_id': ventaId,
        'producto_id': it['producto_id'],
        'cantidad': (it['cantidad'] as num?)?.toDouble() ?? 0,
        'tipo': 'ANULACION',
        'created_at': tsMov,
      });
    }
  }

  Future<void> _gestionarSyncAnulacion(
    DatabaseExecutor txn, {
    required int ventaId,
    required Map<String, Object?> row,
    required String motivo,
    required String aliasUsuario,
    required String ts,
  }) async {
    final correlativo = row['correlativo']?.toString();
    final estabaSincronizada =
        ((row['sincronizado'] ?? 0) as num).toInt() == 1;
    if (correlativo != null && correlativo.isNotEmpty && estabaSincronizada) {
      final syncId =
          'anul_venta_${DateTime.now().millisecondsSinceEpoch}_$ventaId';
      await txn.insert('sync_queue_v2', {
        'id': syncId,
        'tabla': 'ventas',
        'operacion': 'ANULAR',
        'datos': jsonEncode({
          'correlativo': correlativo,
          'anulado': true,
          'anulado_motivo': motivo,
          'anulado_at': ts,
          'anulado_por': aliasUsuario,
          'id_local': ventaId,
        }),
        'created_at': ts,
        'intentos': 0,
        'sincronizado': 0,
      });
      return;
    }
    if (!estabaSincronizada) {
      await txn.update(
        'ventas_pendientes',
        {'sincronizado': 1, 'error_msg': null},
        where: 'id = ?',
        whereArgs: [ventaId],
      );
    }
  }

  /// Sincroniza el piso del correlativo local para [serie] usando
  /// `MAX(actual, ultimoNumeroRemoto)`, garantizando que nunca retroceda.
  Future<void> aplicarPisoCorrelativo(
    String serie,
    int ultimoNumeroRemoto,
  ) async {
    final serieNorm = serie.trim().toUpperCase();
    if (serieNorm.isEmpty || ultimoNumeroRemoto <= 0) return;

    final tipoDoc = _tipoDocDesdeSerie(serieNorm);
    final db = await _obtenerDb();
    await db.transaction((txn) async {
      await _aplicarPisoCorrelativoTxn(
        txn,
        tipoDoc,
        serieNorm,
        ultimoNumeroRemoto,
      );
    });
  }

  Future<void> _aplicarPisoCorrelativoTxn(
    DatabaseExecutor txn,
    String tipoDoc,
    String serieNorm,
    int ultimoNumeroRemoto,
  ) async {
    final rows = await txn.query(
      'config_correlativos',
      where: 'tipo_documento = ? AND serie = ?',
      whereArgs: [tipoDoc, serieNorm],
      limit: 1,
    );
    if (rows.isEmpty) {
      await txn.insert('config_correlativos', {
        'tipo_documento': tipoDoc,
        'serie': serieNorm,
        'ultimo_numero': ultimoNumeroRemoto,
      });
      return;
    }
    final actual = (rows.first['ultimo_numero'] as int?) ?? 0;
    if (ultimoNumeroRemoto > actual) {
      await txn.update(
        'config_correlativos',
        {'ultimo_numero': ultimoNumeroRemoto},
        where: 'tipo_documento = ? AND serie = ?',
        whereArgs: [tipoDoc, serieNorm],
      );
    }
  }

  /// Convierte [tipo] en su código SUNAT/interno (`01`, `03` o `00`).
  String tipoDocCodigo(TipoComprobante tipo) {
    switch (tipo) {
      case TipoComprobante.factura:
        return '01';
      case TipoComprobante.boleta:
        return '03';
      case TipoComprobante.notaVenta:
        return '00';
    }
  }

  String _tipoDocDesdeSerie(String serieNorm) {
    if (serieNorm.startsWith('F')) return '01';
    if (serieNorm.startsWith('NV')) return '00';
    return '03';
  }

  String _obtenerSerieDefecto(String tipoDoc) {
    if (tipoDoc == '01') return 'F001';
    if (tipoDoc == '00') return 'NV01';
    return 'B001';
  }

  /// Incrementa y devuelve el siguiente correlativo dentro de una transacción.
  Future<String> siguienteCorrelativoTxn(
    DatabaseExecutor txn,
    String tipoDoc,
  ) async {
    final defaultSerie = _obtenerSerieDefecto(tipoDoc);
    final rows = await txn.query(
      'config_correlativos',
      where: 'tipo_documento = ?',
      whereArgs: [tipoDoc],
      limit: 1,
    );
    String serie;
    int ultimo;
    if (rows.isEmpty) {
      serie = defaultSerie;
      ultimo = 0;
      await txn.insert('config_correlativos', {
        'tipo_documento': tipoDoc,
        'serie': serie,
        'ultimo_numero': ultimo,
      });
    } else {
      serie = rows.first['serie'] as String? ?? defaultSerie;
      ultimo = (rows.first['ultimo_numero'] as int?) ?? 0;
    }
    final nuevo = ultimo + 1;
    await txn.update(
      'config_correlativos',
      {'ultimo_numero': nuevo},
      where: 'tipo_documento = ? AND serie = ?',
      whereArgs: [tipoDoc, serie],
    );
    return '$serie-${nuevo.toString().padLeft(5, '0')}';
  }
}
