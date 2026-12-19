import 'package:sqflite/sqflite.dart';
import '../datos/modelos/producto.dart';
import '../datos/modelos/venta.dart';
import 'db_local/cifrado_db_local.dart';
import 'db_local/db_local_conexion.dart';
import 'db_local/migraciones_db_local.dart';
import 'db_local/repositorio_auditoria_local.dart';
import 'db_local/repositorio_caja_local.dart';
import 'db_local/repositorio_config_local.dart';
import 'db_local/repositorio_documentos_local.dart';
import 'db_local/repositorio_monitoreo_local.dart';
import 'db_local/repositorio_productos_local.dart';
import 'db_local/repositorio_stock_fraccionamiento.dart';
import 'db_local/repositorio_sync_local.dart';
import 'db_local/repositorio_ventas_local.dart';

export 'db_local/migraciones_db_local.dart';
export 'db_local/repositorio_auditoria_local.dart';
export 'db_local/repositorio_caja_local.dart';
export 'db_local/repositorio_config_local.dart';
export 'db_local/repositorio_documentos_local.dart';
export 'db_local/repositorio_monitoreo_local.dart';
export 'db_local/repositorio_productos_local.dart';
export 'db_local/repositorio_stock_fraccionamiento.dart';
export 'db_local/repositorio_sync_local.dart';
export 'db_local/repositorio_ventas_local.dart';

/// Fachada singleton que compone los repositorios locales de SQLite con DI.
class ServicioDbLocal {
  static final ServicioDbLocal _instancia = ServicioDbLocal.conProveedor(
    DbLocalConexion.obtenerDatabase,
  );

  /// Instancia singleton por defecto de [ServicioDbLocal].
  static ServicioDbLocal get instancia => _instancia;

  /// Devuelve la instancia singleton por defecto.
  factory ServicioDbLocal() => _instancia;

  /// Proveedor de conexión SQLite inyectado a los repositorios compuestos.
  final ProveedorDbLocal obtenerDb;

  /// Coordinador de inicialización, migraciones y reset de la base local.
  final MigracionesDbLocal migraciones;

  /// Repositorio de auditoría operativa local.
  final RepositorioAuditoriaLocal auditoria;

  /// Repositorio de configuración de empresa y correlativos.
  final RepositorioConfigLocal config;

  /// Repositorio de cachés cifrados de documentos y clientes.
  final RepositorioDocumentosLocal documentos;

  /// Repositorio de inventario y fraccionamiento automático.
  final RepositorioStockFraccionamiento stock;

  /// Repositorio de catálogo local de productos y códigos de barras.
  final RepositorioProductosLocal productos;

  /// Repositorio de ventas pendientes, historial y correlativos.
  final RepositorioVentasLocal ventas;

  /// Repositorio de turnos de caja y detección de descuadres.
  final RepositorioCajaLocal caja;

  /// Repositorio de colas de sincronización local.
  final RepositorioSyncLocal sync;

  /// Repositorio de métricas locales de monitoreo de API.
  final RepositorioMonitoreoLocal monitoreo;

  /// Crea una fachada componiendo repositorios sobre [obtenerDb].
  ServicioDbLocal.conProveedor(
    this.obtenerDb, {
    CifradoDbLocal cifrado = const CifradoDbLocal(),
  })  : migraciones = MigracionesDbLocal(obtenerDb, cifrado: cifrado),
        auditoria = RepositorioAuditoriaLocal(obtenerDb),
        config = RepositorioConfigLocal(obtenerDb),
        documentos = RepositorioDocumentosLocal(obtenerDb, cifrado: cifrado),
        stock = RepositorioStockFraccionamiento(obtenerDb),
        sync = RepositorioSyncLocal(obtenerDb),
        monitoreo = RepositorioMonitoreoLocal(obtenerDb),
        productos = RepositorioProductosLocal(
          obtenerDb,
          stock: RepositorioStockFraccionamiento(obtenerDb),
        ),
        ventas = RepositorioVentasLocal(
          obtenerDb,
          cifrado: cifrado,
          stock: RepositorioStockFraccionamiento(obtenerDb),
        ),
        caja = RepositorioCajaLocal(
          obtenerDb,
          auditoria: RepositorioAuditoriaLocal(obtenerDb),
          sync: RepositorioSyncLocal(obtenerDb),
        );

  /// Obtiene la instancia singleton compartida de la base de datos SQLite.
  static Future<Database> get database => DbLocalConexion.obtenerDatabase();

  /// Registra un evento en `audit_logs`.
  static Future<void> logAudit({
    required String accion,
    String? usuario,
    String? detalle,
  }) =>
      _instancia.auditoria.guardarAudit(
        accion: accion,
        usuario: usuario,
        detalle: detalle,
      );

  /// Obtiene los registros más recientes de `audit_logs`.
  static Future<List<Map<String, dynamic>>> obtenerAuditLogs({
    int limit = 50,
  }) =>
      _instancia.auditoria.obtenerAuditLogs(limit: limit);

  /// Registra una métrica de llamada API en `monitoreo_api`.
  static Future<void> registrarMetricaAPI({
    required String metodo,
    required double latencia,
    required bool exito,
  }) =>
      _instancia.monitoreo.registrarMetricaAPI(
        metodo: metodo,
        latencia: latencia,
        exito: exito,
      );

  /// Cuenta operaciones pendientes en `sync_queue_v2`.
  static Future<int> countPendingSync() => _instancia.sync.countPendingSync();

  /// Devuelve la configuración de empresa local, si existe.
  static Future<Map<String, dynamic>?> getEmpresaConfig() =>
      _instancia.config.getEmpresaConfig();

  /// Inserta o actualiza la configuración local de empresa.
  static Future<void> upsertEmpresaConfig(Map<String, dynamic> values) =>
      _instancia.config.upsertEmpresaConfig(values);

  /// Inserta o actualiza un cliente cifrado en `clientes_cache`.
  static Future<void> upsertClienteCache({
    required String numero,
    required String nombre,
    String? direccion,
    required String tipo,
  }) =>
      _instancia.documentos.upsertClienteCache(
        numero: numero,
        nombre: nombre,
        direccion: direccion,
        tipo: tipo,
      );

  /// Obtiene los ítems pertenecientes a la venta [ventaId].
  static Future<List<Map<String, dynamic>>> obtenerItemsDeVenta(int ventaId) =>
      _instancia.ventas.obtenerItemsDeVenta(ventaId);

  /// Busca y descifra un documento cacheado por número o blind index.
  static Future<Map<String, dynamic>?> getCachedDocument(String numero) =>
      _instancia.documentos.getCachedDocument(numero);

  /// Guarda en `document_cache` un documento cifrado con expiración.
  static Future<void> saveDocumentCache({
    required String numero,
    required String tipo,
    required String nombre,
    String? direccion,
    required DateTime expiresAt,
  }) =>
      _instancia.documentos.saveDocumentCache(
        numero: numero,
        tipo: tipo,
        nombre: nombre,
        direccion: direccion,
        expiresAt: expiresAt,
      );

  /// Elimina documentos expirados de `document_cache`.
  static Future<void> purgeExpiredDocuments() =>
      _instancia.documentos.purgeExpiredDocuments();

  /// Inserta o actualiza un producto y sus presentaciones localmente.
  static Future<void> upsertProducto(Producto producto) =>
      _instancia.productos.upsertProducto(producto);

  /// Establece manualmente la serie y correlativo de un tipo de documento.
  static Future<void> setCorrelativoManual({
    required String tipoDoc,
    required String serie,
    required int ultimoNumero,
  }) =>
      _instancia.config.setCorrelativoManual(
        tipoDoc: tipoDoc,
        serie: serie,
        ultimoNumero: ultimoNumero,
      );

  /// Obtiene la configuración de correlativo para [tipoDoc].
  static Future<Map<String, dynamic>?> getCorrelativoConfig({
    required String tipoDoc,
  }) =>
      _instancia.config.obtenerCorrelativoConfig(tipoDoc: tipoDoc);

  /// Lista todos los correlativos locales configurados.
  static Future<List<Map<String, dynamic>>> getAllCorrelativos() =>
      _instancia.config.getAllCorrelativos();

  /// Sincroniza la tabla local `config_correlativos` desde Supabase.
  static Future<void> syncCorrelativosDesdeSupabase(
    List<Map<String, dynamic>> rows,
  ) =>
      _instancia.config.syncCorrelativosDesdeSupabase(rows);

  /// Inserta o actualiza en lote una lista de productos.
  static Future<void> upsertProductos(List<Producto> productos) =>
      _instancia.productos.upsertProductos(productos);

  /// Busca productos locales por texto libre o ubicación.
  static Future<List<Producto>> buscarLocal(String query) =>
      _instancia.productos.buscarLocal(query);

  /// Devuelve el top 10 de productos más vendidos o recientes.
  static Future<List<Producto>> obtenerTop10() =>
      _instancia.productos.obtenerTop10();

  /// Recupera un producto por su identificador.
  static Future<Producto?> getProductoById(String id) =>
      _instancia.productos.getProductoById(id);

  /// Busca productos asociados a un código de barras.
  static Future<List<Producto>> buscarPorCodigoBarras(String codigo) =>
      _instancia.productos.buscarPorCodigoBarras(codigo);

  /// Vincula localmente un código de barras a un producto y encola sync.
  static Future<void> vincularCodigoLocal(
    String codigo,
    String productoId, {
    String? variante,
  }) =>
      _instancia.productos.vincularCodigoLocal(
        codigo,
        productoId,
        variante: variante,
      );

  /// Desvincula localmente un código de barras y encola sync.
  static Future<void> desvincularCodigoLocal(
    String codigo,
    String productoId,
  ) =>
      _instancia.productos.desvincularCodigoLocal(codigo, productoId);

  /// Consulta los vínculos registrados para un código de barras.
  static Future<List<Map<String, dynamic>>> getVinculosPorCodigo(
    String codigo,
  ) =>
      _instancia.productos.getVinculosPorCodigo(codigo);

  /// Incrementa contadores locales de venta por producto y encola `SALE_EVENT`.
  static Future<void> registrarVentaLocal(List<ItemCarrito> items) =>
      _instancia.productos.registrarVentaLocal(items);

  /// Cuenta la cantidad total de productos en caché local.
  static Future<int> contarProductos() => _instancia.productos.contarProductos();

  /// Siembra productos iniciales si la tabla `productos_cache` está vacía.
  static Future<void> seedIfEmpty() => _instancia.productos.seedIfEmpty();

  /// Persiste una venta pendiente de forma atómica con correlativo e idempotencia.
  static Future<({int ventaId, String correlativo})>
      guardarVentaPendienteAtomica({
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
  }) =>
      _instancia.ventas.guardarVentaPendienteAtomica(
        items: items,
        total: total,
        subtotal: subtotal,
        igv: igv,
        aliasVendedor: aliasVendedor,
        documentoCliente: documentoCliente,
        nombreCliente: nombreCliente,
        appVersion: appVersion,
        tipoComprobante: tipoComprobante,
        correlativo: correlativo,
        metodoPago: metodoPago,
        estaSincronizado: estaSincronizado,
        orderListId: orderListId,
        idempotencyKey: idempotencyKey,
      );

  /// Persiste una venta pendiente desde un JSON ya serializado.
  static Future<int> guardarVentaPendiente({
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
  }) =>
      _instancia.ventas.guardarVentaPendiente(
        itemsJson: itemsJson,
        total: total,
        aliasVendedor: aliasVendedor,
        subtotal: subtotal,
        igv: igv,
        documentoCliente: documentoCliente,
        nombreCliente: nombreCliente,
        appVersion: appVersion,
        correlativo: correlativo,
        metodoPago: metodoPago,
      );

  /// Elimina ventas sincronizadas y entradas de cola legacy antiguas.
  static Future<int> purgarDatosAntiguos() =>
      _instancia.ventas.purgarDatosAntiguos();

  /// Reserva y devuelve las ventas pendientes de sincronización.
  static Future<List<Map<String, dynamic>>> obtenerVentasPendientes() =>
      _instancia.ventas.obtenerVentasPendientes();

  /// Registra el mensaje de error de sincronización de una venta.
  static Future<void> registrarErrorSincronizacion(int id, String error) =>
      _instancia.ventas.registrarErrorSincronizacion(id, error);

  /// Devuelve las últimas ventas registradas en SQLite.
  static Future<List<Map<String, dynamic>>> getUltimasVentas({
    int limit = 100,
    bool includeAnuladas = false,
  }) =>
      _instancia.ventas.getUltimasVentas(
        limit: limit,
        includeAnuladas: includeAnuladas,
      );

  /// Busca ventas por correlativo o ID numérico.
  static Future<List<Map<String, dynamic>>> buscarVentasPorCorrelativo(
    String query, {
    int limit = 100,
    bool includeAnuladas = true,
  }) =>
      _instancia.ventas.buscarVentasPorCorrelativo(
        query,
        limit: limit,
        includeAnuladas: includeAnuladas,
      );

  /// Marca una venta como sincronizada con el servidor.
  static Future<void> marcarVentaSincronizada(int id) =>
      _instancia.ventas.marcarVentaSincronizada(id);

  /// Marca una venta local como despachada.
  static Future<void> marcarDespachado(int id) =>
      _instancia.ventas.marcarDespachado(id);

  /// Anula una venta local de forma atómica y gestiona su sincronización.
  static Future<bool> anularVentaLocal({
    required int ventaId,
    required String motivo,
    required String aliasUsuario,
  }) =>
      _instancia.ventas.anularVentaLocal(
        ventaId: ventaId,
        motivo: motivo,
        aliasUsuario: aliasUsuario,
      );

  /// Devuelve el turno de caja abierto más reciente.
  static Future<Map<String, dynamic>?> obtenerTurnoCajaAbierto() =>
      _instancia.caja.obtenerTurnoCajaAbierto();

  /// Abre un turno de caja o retorna el ID del turno activo.
  static Future<int> abrirTurnoCaja({
    required double montoApertura,
    required String aliasUsuario,
  }) =>
      _instancia.caja.abrirTurnoCaja(
        montoApertura: montoApertura,
        aliasUsuario: aliasUsuario,
      );

  /// Calcula el resumen de ventas del turno de caja abierto.
  static Future<Map<String, dynamic>> obtenerResumenTurnoActual() =>
      _instancia.caja.obtenerResumenTurnoActual();

  /// Cierra un turno de caja y registra descuadres cuando corresponde.
  static Future<bool> cerrarTurnoCaja({
    required int turnoId,
    required double montoCierreReal,
    required String aliasUsuario,
    String? observaciones,
  }) =>
      _instancia.caja.cerrarTurnoCaja(
        turnoId: turnoId,
        montoCierreReal: montoCierreReal,
        aliasUsuario: aliasUsuario,
        observaciones: observaciones,
      );

  /// Lista la cola legacy `sync_queue`.
  static Future<List<Map<String, dynamic>>> obtenerSyncQueue() =>
      _instancia.sync.obtenerSyncQueue();

  /// Elimina una entrada de la cola legacy `sync_queue`.
  static Future<void> eliminarDeSyncQueue(int id) =>
      _instancia.sync.eliminarDeSyncQueue(id);

  /// Elimina un producto local y encola `DELETE` en `sync_queue_v2`.
  static Future<void> eliminarProducto(String id, {String? sku}) =>
      _instancia.productos.eliminarProducto(id, sku: sku);

  /// Elimina un producto solo en el caché local.
  static Future<void> eliminarProductoLocal(String id) =>
      _instancia.productos.eliminarProductoLocal(id);

  /// Inserta o reemplaza una operación en `sync_queue_v2`.
  static Future<void> insertarEnSyncQueueV2({
    required String id,
    required String tabla,
    required String operacion,
    required String datosJson,
  }) =>
      _instancia.sync.insertarEnSyncQueueV2(
        id: id,
        tabla: tabla,
        operacion: operacion,
        datosJson: datosJson,
      );

  /// Encola una actualización de `document_cache` en `sync_queue_v2`.
  static Future<void> enqueueDocumentoCache(Map<String, dynamic> payload) =>
      _instancia.sync.enqueueDocumentoCache(payload);

  /// Obtiene operaciones pendientes en `sync_queue_v2`.
  static Future<List<Map<String, dynamic>>> obtenerSyncQueueV2Pendiente() =>
      _instancia.sync.obtenerSyncQueueV2Pendiente();

  /// Marca como sincronizado un ítem de `sync_queue_v2`.
  static Future<void> marcarSyncQueueV2Sincronizado(String id) =>
      _instancia.sync.marcarSyncQueueV2Sincronizado(id);

  /// Registra un intento fallido en `sync_queue_v2`.
  static Future<void> registrarIntentoSyncQueueV2(String id, String? error) =>
      _instancia.sync.registrarIntentoSyncQueueV2(id, error);

  /// Evalúa si existen elementos en alerta dentro de `sync_queue_v2`.
  static Future<bool> existeSyncQueueV2EnAlerta({
    Duration threshold = const Duration(hours: 12),
  }) =>
      _instancia.sync.existeSyncQueueV2EnAlerta(threshold: threshold);

  /// Limpia registros sincronizados antiguos de `sync_queue_v2`.
  static Future<void> limpiarSyncQueueV2Antigua() =>
      _instancia.sync.limpiarSyncQueueV2Antigua();

  /// Obtiene el stock local legacy de un producto.
  static Future<int> obtenerStockLocal(String productId) =>
      _instancia.productos.obtenerStockLocal(productId);

  /// Decrementa stock con versionado (compatibilidad legacy).
  static Future<void> decrementarStockConVersioning(
    String productId,
    int cantidad,
  ) =>
      _instancia.productos.decrementarStockConVersioning(productId, cantidad);

  /// Descuenta stock con fraccionamiento automático de paquetes mayores.
  static Future<void> descontarStockConFraccionamiento({
    required String depositoId,
    required String productoId,
    required String presentacionId,
    int cantidad = 1,
  }) =>
      _instancia.productos.descontarStockConFraccionamiento(
        depositoId: depositoId,
        productoId: productoId,
        presentacionId: presentacionId,
        cantidad: cantidad,
      );

  /// Lista productos modificados localmente (`local_version > 0`).
  static Future<List<Producto>> obtenerProductosModificadosLocalmente() =>
      _instancia.productos.obtenerProductosModificadosLocalmente();

  /// Limpia todas las tablas operativas locales de SQLite.
  static Future<void> hardResetDatabase() =>
      _instancia.migraciones.hardResetDatabase();
}
