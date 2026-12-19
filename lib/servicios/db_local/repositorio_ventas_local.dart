import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import '../../datos/modelos/producto.dart';
import '../../datos/modelos/venta.dart';
import '../../utilidades/registro_app.dart';
import 'cifrado_db_local.dart';
import 'db_local_conexion.dart';
import 'repositorio_stock_fraccionamiento.dart';
import 'repositorio_ventas_consulta.dart';
import 'repositorio_ventas_operaciones.dart';

/// Repositorio local de ventas: persistencia atómica, estado, consulta y correlativos.
class RepositorioVentasLocal {
  final ProveedorDbLocal _obtenerDb;
  final CifradoDbLocal _cifrado;
  final RepositorioStockFraccionamiento _stock;
  final RepositorioVentasConsulta _consulta;
  final RepositorioVentasOperaciones _operaciones;

  /// Crea el repositorio de ventas con dependencias locales inyectadas.
  RepositorioVentasLocal(
    this._obtenerDb, {
    CifradoDbLocal cifrado = const CifradoDbLocal(),
    RepositorioStockFraccionamiento? stock,
    RepositorioVentasConsulta? consulta,
    RepositorioVentasOperaciones? operaciones,
  })  : _cifrado = cifrado,
        _stock = stock ?? RepositorioStockFraccionamiento(_obtenerDb),
        _consulta = consulta ??
            RepositorioVentasConsulta(_obtenerDb, cifrado: cifrado),
        _operaciones = operaciones ?? RepositorioVentasOperaciones(_obtenerDb);

  String _generarUuidV4() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// Guarda la venta, sus ítems y descuenta stock local de forma atómica.
  Future<({int ventaId, String correlativo})> guardarVentaPendienteAtomica({
    required List<ItemCarrito> items,
    required double total,
    required double subtotal,
    required double igv,
    required String aliasVendedor,
    String? documentoCliente,
    String? nombreCliente,
    String? appVersion,
    TipoComprobante tipoComprobante = TipoComprobante.boleta,
    String? correlativo,
    String metodoPago = 'EFECTIVO',
    bool estaSincronizado = false,
    String? orderListId,
    String? idempotencyKey,
  }) async {
    final db = await _obtenerDb();
    final idempKeyFinal =
        (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
            ? idempotencyKey.trim()
            : _generarUuidV4();

    return await db.transaction((txn) async {
      final itemsData = _serializarItems(items);
      final pii = await _cifrarDatosCliente(documentoCliente, nombreCliente);
      final corrFinal = correlativo ??
          await _operaciones.siguienteCorrelativoTxn(
            txn,
            _operaciones.tipoDocCodigo(tipoComprobante),
          );

      final ventaId = await txn.insert('ventas_pendientes', {
        'total': total,
        'subtotal': subtotal,
        'igv': igv,
        'documento_cliente': pii.documento,
        'documento_cliente_hash': pii.documentoHash,
        'nombre_cliente': pii.nombre,
        'alias_vendedor': aliasVendedor,
        'app_version': appVersion,
        'correlativo': corrFinal,
        'creado_at': DateTime.now().toIso8601String(),
        'metodo_pago': metodoPago,
        'sincronizado': estaSincronizado ? 1 : 0,
        'despachado': 0,
        'anulado': 0,
        'estado': estaSincronizado ? 'OK' : 'PENDIENTE',
        'estado_sunat': estaSincronizado ? 'EMITIDO' : 'PENDIENTE',
        'items_json': jsonEncode(itemsData),
        'order_list_id': orderListId,
        'idempotency_key': idempKeyFinal,
      });

      await _guardarItemsYDescontarStockTxn(txn, ventaId, items);

      RegistroApp.info(
        'Venta atómica guardada: ID=$ventaId, corr=$corrFinal, items=${items.length}',
        tag: 'LOCAL_DB',
      );
      return (ventaId: ventaId, correlativo: corrFinal);
    });
  }

  List<Map<String, Object?>> _serializarItems(List<ItemCarrito> items) {
    return items
        .map((i) => {
              'producto_id': i.producto.id,
              'id': i.producto.id,
              'sku': i.producto.skuCode.isNotEmpty
                  ? i.producto.skuCode
                  : i.producto.id,
              'sku_code': i.producto.skuCode,
              'nombre': i.producto.nombre,
              'marca': i.producto.marca,
              'cantidad': i.cantidad,
              'presentacion_id': i.presentacion.id,
              'presentacion_nombre': i.presentacion.name,
              'conversion_factor': i.presentacion.conversionFactor,
              'unidades_totales': i.unidadesTotales,
              'precio': i.precioActual,
              'precio_normal': i.presentacion.getPriceByType('NORMAL'),
              'precio_override': i.manualPriceOverride,
              'precio_lock_manual': i.manualPriceLocked,
              'afectacion_igv': i.afectacionIgv,
              'subtotal': i.subtotal,
            })
        .toList();
  }

  Future<({String? documento, String? nombre, String? documentoHash})>
      _cifrarDatosCliente(
    String? documentoCliente,
    String? nombreCliente,
  ) async {
    final enc = await _cifrado.obtenerCifrador();
    if (enc == null) {
      if (documentoCliente != null || nombreCliente != null) {
        RegistroApp.warn(
          'ServicioCifrado no disponible; PII se guardará sin cifrar',
          tag: 'LOCAL_DB',
        );
      }
      final hash = await _cifrado.blindIndexDocumento(documentoCliente);
      return (
        documento: documentoCliente,
        nombre: nombreCliente,
        documentoHash: hash,
      );
    }

    String? encryptedDocumento = documentoCliente;
    String? encryptedNombre = nombreCliente;
    String? documentoHash;
    if (documentoCliente != null && documentoCliente.isNotEmpty) {
      encryptedDocumento = _cifrado.cifrarCampo(enc, documentoCliente);
      documentoHash = await _cifrado.blindIndexDocumento(documentoCliente);
    }
    if (nombreCliente != null && nombreCliente.isNotEmpty) {
      encryptedNombre = _cifrado.cifrarCampo(enc, nombreCliente);
    }
    return (
      documento: encryptedDocumento,
      nombre: encryptedNombre,
      documentoHash: documentoHash,
    );
  }

  Future<void> _guardarItemsYDescontarStockTxn(
    DatabaseExecutor txn,
    int ventaId,
    List<ItemCarrito> items,
  ) async {
    final ahoraTs = DateTime.now().toIso8601String();
    for (final item in items) {
      await txn.insert('venta_items', {
        'venta_id': ventaId,
        'producto_id': item.producto.id,
        'producto_nombre': item.producto.nombre,
        'sku': item.producto.skuCode.isNotEmpty
            ? item.producto.skuCode
            : item.producto.id,
        'presentacion_id': item.presentacion.id,
        'presentacion_nombre': item.presentacion.name,
        'cantidad': item.cantidad,
        'precio_unitario': item.precioActual,
        'subtotal': item.subtotal,
        'creado_at': ahoraTs,
      });

      if (item.producto.id.isNotEmpty && item.presentacion.id.isNotEmpty) {
        try {
          await _stock.descontarStockConFraccionamientoTxn(
            txn,
            depositoId: 'principal',
            productoId: item.producto.id,
            presentacionId: item.presentacion.id,
            cantidad: item.cantidad,
          );
        } catch (e) {
          RegistroApp.warning(
            'Aviso al descontar stock de ${item.producto.nombre}: $e',
            tag: 'STOCK',
          );
        }
      }
    }
  }

  /// Inserta una venta pendiente serializada en JSON con cifrado PII.
  Future<int> guardarVentaPendiente({
    required String itemsJson,
    required double total,
    required String aliasVendedor,
    required double subtotal,
    required double igv,
    String? documentoCliente,
    String? nombreCliente,
    String? appVersion,
    String? correlativo,
    String metodoPago = 'EFECTIVO',
  }) async {
    final db = await _obtenerDb();
    final pii = await _cifrarDatosCliente(documentoCliente, nombreCliente);
    return await db.insert('ventas_pendientes', {
      'items_json': itemsJson,
      'total': total,
      'subtotal': subtotal,
      'igv': igv,
      'documento_cliente': pii.documento,
      'documento_cliente_hash': pii.documentoHash,
      'nombre_cliente': pii.nombre,
      'alias_vendedor': aliasVendedor,
      'app_version': appVersion,
      'correlativo': correlativo,
      'creado_at': DateTime.now().toIso8601String(),
      'metodo_pago': metodoPago,
      'sincronizado': 0,
      'despachado': 0,
      'anulado': 0,
    });
  }

  /// Registra el error de sincronización de una venta pendiente.
  Future<void> registrarErrorSincronizacion(int id, String error) async {
    final db = await _obtenerDb();
    await db.update(
      'ventas_pendientes',
      {'estado': 'ERROR', 'error_msg': error},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Marca una venta como sincronizada exitosamente.
  Future<void> marcarVentaSincronizada(int id) async {
    final db = await _obtenerDb();
    await db.update(
      'ventas_pendientes',
      {'sincronizado': 1, 'estado': 'OK', 'error_msg': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Marca una venta local como despachada.
  Future<void> marcarDespachado(int id) async {
    final db = await _obtenerDb();
    await db.update(
      'ventas_pendientes',
      {'despachado': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Delegación de lectura de ítems al repositorio de consultas.
  Future<List<Map<String, dynamic>>> obtenerItemsDeVenta(int ventaId) =>
      _consulta.obtenerItemsDeVenta(ventaId);

  /// Delegación de purga al repositorio de consultas.
  Future<int> purgarDatosAntiguos() => _consulta.purgarDatosAntiguos();

  /// Delegación de ventas pendientes al repositorio de consultas.
  Future<List<Map<String, dynamic>>> obtenerVentasPendientes() =>
      _consulta.obtenerVentasPendientes();

  /// Delegación de últimas ventas al repositorio de consultas.
  Future<List<Map<String, dynamic>>> getUltimasVentas({
    int limit = 100,
    bool includeAnuladas = false,
  }) =>
      _consulta.getUltimasVentas(
        limit: limit,
        includeAnuladas: includeAnuladas,
      );

  /// Delegación de búsqueda por correlativo al repositorio de consultas.
  Future<List<Map<String, dynamic>>> buscarVentasPorCorrelativo(
    String query, {
    int limit = 100,
    bool includeAnuladas = true,
  }) =>
      _consulta.buscarVentasPorCorrelativo(
        query,
        limit: limit,
        includeAnuladas: includeAnuladas,
      );

  /// Delegación de anulación atómica al repositorio de operaciones.
  Future<bool> anularVentaLocal({
    required int ventaId,
    required String motivo,
    required String aliasUsuario,
  }) =>
      _operaciones.anularVentaLocal(
        ventaId: ventaId,
        motivo: motivo,
        aliasUsuario: aliasUsuario,
      );

  /// Sincroniza el piso del correlativo local para [serie] garantizando monotonía.
  Future<void> aplicarPisoCorrelativo(
    String serie,
    int ultimoNumeroRemoto,
  ) =>
      _operaciones.aplicarPisoCorrelativo(serie, ultimoNumeroRemoto);

  /// Atajo estático compatible con llamadores existentes.
  static Future<void> sincronizarPisoCorrelativo(
    String serie,
    int ultimoNumeroRemoto,
  ) {
    return RepositorioVentasLocal(DbLocalConexion.obtenerDatabase)
        .aplicarPisoCorrelativo(serie, ultimoNumeroRemoto);
  }
}
