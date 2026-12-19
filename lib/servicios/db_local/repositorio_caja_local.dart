import 'dart:convert';
import 'db_local_conexion.dart';
import 'repositorio_auditoria_local.dart';
import 'repositorio_sync_local.dart';

/// Repositorio local para apertura, resumen y cierre de turnos de caja.
class RepositorioCajaLocal {
  final ProveedorDbLocal _obtenerDb;
  final RepositorioAuditoriaLocal _auditoria;
  final RepositorioSyncLocal _sync;

  /// Crea el repositorio de caja con dependencias locales inyectadas.
  RepositorioCajaLocal(
    this._obtenerDb, {
    RepositorioAuditoriaLocal? auditoria,
    RepositorioSyncLocal? sync,
  })  : _auditoria = auditoria ?? RepositorioAuditoriaLocal(_obtenerDb),
        _sync = sync ?? RepositorioSyncLocal(_obtenerDb);

  /// Obtiene el turno de caja abierto más reciente, o `null` si no existe.
  Future<Map<String, dynamic>?> obtenerTurnoCajaAbierto() async {
    final db = await _obtenerDb();
    final rows = await db.query(
      'caja_turnos',
      where: 'estado = ?',
      whereArgs: ['ABIERTO'],
      orderBy: 'abierto_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Map<String, dynamic>.from(rows.first);
  }

  /// Abre un nuevo turno de caja o reutiliza el identificador del ya abierto.
  Future<int> abrirTurnoCaja({
    required double montoApertura,
    required String aliasUsuario,
  }) async {
    final db = await _obtenerDb();
    final abierto = await obtenerTurnoCajaAbierto();
    if (abierto != null) {
      return (abierto['id'] as num).toInt();
    }
    return db.insert('caja_turnos', {
      'abierto_at': DateTime.now().toIso8601String(),
      'monto_apertura': montoApertura,
      'estado': 'ABIERTO',
      'abierto_por': aliasUsuario,
    });
  }

  /// Calcula el resumen de ventas no anuladas acumuladas en el turno actual.
  Future<Map<String, dynamic>> obtenerResumenTurnoActual() async {
    final db = await _obtenerDb();
    final turno = await obtenerTurnoCajaAbierto();
    if (turno == null) {
      return {
        'hay_turno_abierto': false,
        'turno': null,
        'conteo_ventas': 0,
        'total_efectivo': 0.0,
        'total_yapeplin': 0.0,
        'total_tarjeta': 0.0,
        'total_general': 0.0,
      };
    }

    final abiertoAt = (turno['abierto_at'] ?? '').toString();
    final rows = await db.query(
      'ventas_pendientes',
      where: 'creado_at >= ? AND (anulado IS NULL OR anulado = 0)',
      whereArgs: [abiertoAt],
    );

    final totales = _sumarPorMetodoPago(rows);
    return {
      'hay_turno_abierto': true,
      'turno': turno,
      'conteo_ventas': rows.length,
      'total_efectivo': totales.efectivo,
      'total_yapeplin': totales.yapeplin,
      'total_tarjeta': totales.tarjeta,
      'total_general': totales.efectivo + totales.yapeplin + totales.tarjeta,
    };
  }

  ({double efectivo, double yapeplin, double tarjeta}) _sumarPorMetodoPago(
    List<Map<String, Object?>> rows,
  ) {
    double efe = 0, yap = 0, tar = 0;
    for (final r in rows) {
      final total = ((r['total'] ?? 0) as num).toDouble();
      final metodo = (r['metodo_pago'] ?? 'EFECTIVO').toString().toUpperCase();
      if (metodo == 'EFECTIVO') {
        efe += total;
      } else if (metodo == 'YAPEPLIN' ||
          metodo == 'YAPE/PLIN' ||
          metodo == 'YAPE_PLIN') {
        yap += total;
      } else if (metodo == 'TARJETA') {
        tar += total;
      } else {
        efe += total;
      }
    }
    return (efectivo: efe, yapeplin: yap, tarjeta: tar);
  }

  /// Cierra un turno abierto y audita/encola descuadres cuando `diferencia != 0`.
  Future<bool> cerrarTurnoCaja({
    required int turnoId,
    required double montoCierreReal,
    required String aliasUsuario,
    String? observaciones,
  }) async {
    final db = await _obtenerDb();
    final rows = await db.query(
      'caja_turnos',
      where: 'id = ? AND estado = ?',
      whereArgs: [turnoId, 'ABIERTO'],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final turno = rows.first;
    final abiertoAt = (turno['abierto_at'] ?? '').toString();
    final montoApertura = ((turno['monto_apertura'] ?? 0) as num).toDouble();

    final ventas = await db.query(
      'ventas_pendientes',
      columns: ['total', 'metodo_pago'],
      where: 'creado_at >= ? AND (anulado IS NULL OR anulado = 0)',
      whereArgs: [abiertoAt],
    );
    final efectivoTurno = _sumarPorMetodoPago(ventas).efectivo;
    final montoTeorico = montoApertura + efectivoTurno;
    final diferencia = montoCierreReal - montoTeorico;

    await db.update(
      'caja_turnos',
      {
        'cerrado_at': DateTime.now().toIso8601String(),
        'monto_cierre_real': montoCierreReal,
        'monto_teorico': montoTeorico,
        'diferencia': diferencia,
        'estado': 'CERRADO',
        'cerrado_por': aliasUsuario,
        'observaciones': observaciones,
      },
      where: 'id = ?',
      whereArgs: [turnoId],
    );

    if (diferencia != 0) {
      await _registrarDescuadre(
        turnoId: turnoId,
        montoTeorico: montoTeorico,
        montoCierreReal: montoCierreReal,
        diferencia: diferencia,
        aliasUsuario: aliasUsuario,
        observaciones: observaciones,
      );
    }
    return true;
  }

  Future<void> _registrarDescuadre({
    required int turnoId,
    required double montoTeorico,
    required double montoCierreReal,
    required double diferencia,
    required String aliasUsuario,
    String? observaciones,
  }) async {
    final detalleDesc =
        'Descuadre de caja. Turno ID: $turnoId. Esperado: \$${montoTeorico.toStringAsFixed(2)}. Real: \$${montoCierreReal.toStringAsFixed(2)}. Diferencia: \$${diferencia.toStringAsFixed(2)}. Obs: ${observaciones ?? "N/A"}';

    await _auditoria.guardarAudit(
      accion: 'DESCUADRE_CAJA',
      usuario: aliasUsuario,
      detalle: detalleDesc,
    );

    final syncId =
        'audit_caja_${turnoId}_${DateTime.now().millisecondsSinceEpoch}';
    final datosAudit = {
      'schema_name': 'public',
      'table_name': 'caja_turnos',
      'operation': 'DESCUADRE_CAJA',
      'record': {
        'turno_id': turnoId,
        'detalle': detalleDesc,
        'usuario': aliasUsuario,
      },
      'changed_by': aliasUsuario,
    };

    await _sync.insertarEnSyncQueueV2(
      id: syncId,
      tabla: 'audit_log',
      operacion: 'INSERT',
      datosJson: jsonEncode(datosAudit),
    );
  }
}
