import 'package:sqflite/sqflite.dart';
import '../../utilidades/registro_app.dart';
import 'db_local_conexion.dart';

/// Repositorio local de inventario por depósito y fraccionamiento automático.
class RepositorioStockFraccionamiento {
  final ProveedorDbLocal _obtenerDb;

  /// Crea el repositorio de stock recibiendo el proveedor de base de datos.
  const RepositorioStockFraccionamiento(this._obtenerDb);

  /// Descuenta stock en una transacción abriendo paquetes mayores si hace falta.
  Future<void> descontarStockConFraccionamiento({
    required String depositoId,
    required String productoId,
    required String presentacionId,
    int cantidad = 1,
  }) async {
    final db = await _obtenerDb();
    await db.transaction((txn) async {
      await descontarStockConFraccionamientoTxn(
        txn,
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId,
        cantidad: cantidad,
      );
    });
  }

  /// Versión transaccional para descontar stock dentro del guardado de venta.
  Future<void> descontarStockConFraccionamientoTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    int cantidad = 1,
  }) async {
    await _asegurarStockParaVentaTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presentacionId,
      cantidad: cantidad,
    );
    await _aplicarDeltaStockTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presentacionId,
      delta: -cantidad,
    );
  }

  /// Devuelve el stock local legacy del producto (reservado para compatibilidad).
  Future<int> obtenerStockLocal(String productId) async {
    return 0;
  }

  /// Decrementa stock con versionado (no-op conservado por compatibilidad).
  Future<void> decrementarStockConVersioning(
    String productId,
    int cantidad,
  ) async {
    return;
  }

  Future<void> _asegurarStockParaVentaTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    required int cantidad,
  }) async {
    final factorTarget = await _obtenerFactorPresentacionTxn(
      txn,
      productoId,
      presentacionId,
    );
    while (await _stockInsuficienteTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presentacionId,
      cantidad: cantidad,
    )) {
      await _abrirUnPaqueteParaPresentacionTxn(
        txn,
        depositoId: depositoId,
        productoId: productoId,
        presTargetId: presentacionId,
        factorTarget: factorTarget,
      );
    }
  }

  Future<bool> _stockInsuficienteTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    required int cantidad,
  }) async {
    final disponible = await _obtenerStockTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presentacionId,
    );
    return disponible < cantidad;
  }

  Future<void> _abrirUnPaqueteParaPresentacionTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presTargetId,
    required int factorTarget,
  }) async {
    final mayor = await _buscarPresentacionMayorConStockTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      factorMinimo: factorTarget,
    );
    if (mayor == null) throw StateError('Stock insuficiente');
    await _abrirPaqueteDesdeMayorTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presMayorId: mayor.$1,
      factorMayor: mayor.$2,
      presTargetId: presTargetId,
      factorTarget: factorTarget,
    );
  }

  Future<int> _obtenerFactorPresentacionTxn(
    DatabaseExecutor txn,
    String productoId,
    String presentacionId,
  ) async {
    final rows = await txn.query(
      'presentaciones',
      columns: ['factor'],
      where: 'producto_id = ? AND id = ?',
      whereArgs: [productoId, presentacionId],
      limit: 1,
    );
    if (rows.isEmpty) return 1;
    return ((rows.first['factor'] ?? 1) as num).toInt().clamp(1, 1000000);
  }

  Future<int> _obtenerStockTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
  }) async {
    final rows = await txn.query(
      'stock_depositos',
      columns: ['cantidad'],
      where: 'deposito_id = ? AND producto_id = ? AND presentacion_id = ?',
      whereArgs: [depositoId, productoId, presentacionId],
      limit: 1,
    );
    return rows.isEmpty ? 0 : ((rows.first['cantidad'] ?? 0) as num).toInt();
  }

  Future<void> _aplicarDeltaStockTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    required int delta,
  }) async {
    final actual = await _obtenerStockTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presentacionId,
    );
    final nuevo = actual + delta;
    if (nuevo < 0) throw StateError('Stock insuficiente');
    await _setStockTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presentacionId,
      cantidad: nuevo,
    );
  }

  Future<void> _setStockTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presentacionId,
    required int cantidad,
  }) async {
    await txn.insert(
      'stock_depositos',
      {
        'deposito_id': depositoId,
        'producto_id': productoId,
        'presentacion_id': presentacionId,
        'cantidad': cantidad,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<(String, int)?> _buscarPresentacionMayorConStockTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required int factorMinimo,
  }) async {
    final rows = await txn.rawQuery(
      'SELECT p.id AS pres_id, p.factor AS factor '
      'FROM presentaciones p '
      'JOIN stock_depositos s '
      'ON s.deposito_id = ? AND s.producto_id = p.producto_id AND s.presentacion_id = p.id '
      'WHERE p.producto_id = ? AND p.factor > ? AND s.cantidad > 0 '
      'ORDER BY p.factor ASC LIMIT 1',
      [depositoId, productoId, factorMinimo],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return (row['pres_id'].toString(), ((row['factor'] ?? 1) as num).toInt());
  }

  Future<void> _abrirPaqueteDesdeMayorTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presMayorId,
    required int factorMayor,
    required String presTargetId,
    required int factorTarget,
  }) async {
    final unidades = _calcularUnidadesFraccionadas(factorMayor, factorTarget);
    await _moverStockPorAperturaTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presMayorId: presMayorId,
      presTargetId: presTargetId,
      unidades: unidades,
    );
    await _registrarPaqueteAbiertoTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presMayorId: presMayorId,
      presTargetId: presTargetId,
      factorMayor: factorMayor,
      factorTarget: factorTarget,
      unidades: unidades,
    );
    _logAperturaPaquete(
      depositoId: depositoId,
      presMayorId: presMayorId,
      presTargetId: presTargetId,
      unidades: unidades,
    );
  }

  int _calcularUnidadesFraccionadas(int factorMayor, int factorTarget) {
    final ratio = factorTarget <= 0 ? 0 : (factorMayor / factorTarget).floor();
    if (ratio <= 0) throw StateError('Factor inválido para fraccionamiento');
    return ratio;
  }

  Future<void> _moverStockPorAperturaTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presMayorId,
    required String presTargetId,
    required int unidades,
  }) async {
    await _aplicarDeltaStockTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presMayorId,
      delta: -1,
    );
    await _aplicarDeltaStockTxn(
      txn,
      depositoId: depositoId,
      productoId: productoId,
      presentacionId: presTargetId,
      delta: unidades,
    );
  }

  void _logAperturaPaquete({
    required String depositoId,
    required String presMayorId,
    required String presTargetId,
    required int unidades,
  }) {
    RegistroApp.info(
      '[Fraccionamiento] 1 x $presMayorId → +$unidades x $presTargetId ($depositoId)',
      tag: 'INVENTARIO',
    );
  }

  Future<void> _registrarPaqueteAbiertoTxn(
    DatabaseExecutor txn, {
    required String depositoId,
    required String productoId,
    required String presMayorId,
    required String presTargetId,
    required int factorMayor,
    required int factorTarget,
    required int unidades,
  }) async {
    await txn.insert('paquetes_abiertos', {
      'deposito_id': depositoId,
      'producto_id': productoId,
      'presentacion_origen_id': presMayorId,
      'presentacion_destino_id': presTargetId,
      'unidades_generadas': unidades,
      'unidades_restantes': unidades,
      'factor_origen': factorMayor,
      'factor_destino': factorTarget,
      'created_at': DateTime.now().toIso8601String(),
    });
  }
}
