import 'dart:async';
import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/cliente.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'logica/caja_busqueda_service.dart';
import 'logica/caja_carrito_helper.dart';
import 'logica/caja_cobro_orchestrator.dart';
import 'logica/caja_live_sync.dart';
import 'logica/caja_pago_state.dart';

export 'package:bipenc/datos/modelos/producto.dart';
export 'package:bipenc/datos/modelos/metodo_pago.dart';

/// Proveedor de estado del punto de venta (POS) con soporte multi-carrito,
/// búsqueda de productos, sincronización en vivo y orquestación de cobro.
class ProveedorCaja extends ChangeNotifier {
  static const int maxClientes = 5;

  final CajaBusquedaService _busqueda;
  final CajaCobroOrchestrator _cobro;
  final CajaPagoState _pago = CajaPagoState();
  late final CajaLiveSync _liveSync;

  final List<List<ItemCarrito>> _carritos =
      List.generate(maxClientes, (_) => []);
  final List<Cliente?> _clientes =
      List.filled(maxClientes, null, growable: false);

  int _carritoActivoIndex = 0;
  String? _orderListId;
  String? _orderFotoUrl;
  bool _isLoadingDocument = false;
  bool _cajaEnabled = false;
  String? _paymentEventId;

  ProveedorCaja({
    bool testMode = false,
    CajaBusquedaService? busquedaService,
    CajaCobroOrchestrator? cobroOrchestrator,
  })  : _busqueda = busquedaService ?? CajaBusquedaService(),
        _cobro = cobroOrchestrator ?? CajaCobroOrchestrator() {
    _liveSync = CajaLiveSync(
      enableLiveCartSync: !testMode,
      onStateChanged: notifyListeners,
    );
    if (!testMode) {
      _liveSync.iniciarMonitores();
      _loadConfiguracion();
    }
  }

  // ── GETTERS DE ESTADO ───────────────────────────────────────────────────────
  bool get isLoadingDocument => _isLoadingDocument;
  List<ItemCarrito> get items => _carritos[_carritoActivoIndex];
  int get activeCartIndex => _carritoActivoIndex;
  int get maxCarritos => maxClientes;
  Cliente? get clienteActivo => _clientes[_carritoActivoIndex];
  double? get montoAperturaCanguro => 0.0;
  bool get tieneApertura => true;
  bool get cajaOmitida => false;
  bool get cobroHabilitado => true;
  double get ivaRate => _pago.ivaRate;
  bool get cajaEnabled => _cajaEnabled;
  bool get isOnline => _liveSync.isOnline;
  bool get syncAlert => _liveSync.syncAlert;
  String? get orderListId => _orderListId;
  String? get orderFotoUrl => _orderFotoUrl;
  bool get hasPedidoActivo => _orderListId != null;

  bool isCartEmpty(int index) =>
      index < 0 || index >= maxClientes || _carritos[index].isEmpty;
  int cartItemCount(int index) =>
      index >= 0 && index < maxClientes ? _carritos[index].length : 0;

  /// Calcula el total monetario del carrito en [index] sin cambiar el carrito activo.
  double cartTotal(int index) {
    if (index < 0 || index >= maxClientes) return 0.0;
    return _pago.totalCobrar(_carritos[index]);
  }

  // ── MULTI-CARRITO, CLIENTE Y CONFIG ─────────────────────────────────────────
  void cambiarCarrito(int index) {
    if (index < 0 || index >= maxClientes) return;
    _carritoActivoIndex = index;
    _pago.reset();
    _notificarYSincronizar();
  }

  void setCliente(Cliente? cliente) {
    _clientes[_carritoActivoIndex] = cliente;
    notifyListeners();
  }

  Future<void> _loadConfiguracion() async {
    _pago.ivaRate = await ServicioConfiguracion.obtenerIGVActual();
    _cajaEnabled = await ServicioConfiguracion.getCajaEnabled();
    notifyListeners();
  }

  void _notificarYSincronizar() {
    notifyListeners();
    _liveSync.scheduleLiveCartSync(
      carritos: _carritos,
      activeIndex: _carritoActivoIndex,
      maxClientes: maxClientes,
    );
  }

  @override
  void dispose() {
    _liveSync.dispose();
    super.dispose();
  }

  // ── BÚSQUEDA Y VINCULACIÓN DE CÓDIGOS ───────────────────────────────────────
  Future<List<Producto>> buscarPorCodigoAmbiguo(String codigo) =>
      _busqueda.buscarPorCodigoAmbiguo(codigo, isOnline: isOnline);

  Future<Producto?> buscarProducto(String query) async {
    final list = await buscarPorCodigoAmbiguo(query);
    return list.isNotEmpty ? list.first : null;
  }

  Future<void> vincularCodigo(String codigo, Producto producto,
          {String? variante}) =>
      _busqueda.vincularCodigo(codigo, producto, variante: variante);

  Future<void> corregirVinculo(
    String codigo,
    Producto productoAntiguo,
    Producto productoNuevo, {
    String? variante,
  }) =>
      _busqueda.corregirVinculo(codigo, productoAntiguo, productoNuevo,
          variante: variante);

  Future<void> buscarDocumentoCliente(String numero) async {
    final normalized = numero.trim();
    if (normalized.length != 8 && normalized.length != 11) return;
    _isLoadingDocument = true;
    notifyListeners();
    try {
      final cliente = await _busqueda.consultarDocumentoCliente(normalized);
      if (cliente != null) setCliente(cliente);
    } finally {
      _isLoadingDocument = false;
      notifyListeners();
    }
  }

  Future<List<Producto>> buscarProductos(String query) =>
      _busqueda.buscarProductos(query);

  // ── OPERACIONES DE CARRITO ──────────────────────────────────────────────────
  Future<void> agregarProducto(Producto product,
      {int cantidad = 1, Presentacion? presentacion}) async {
    if (await _busqueda.bloquearPorStock(product)) {
      _busqueda.notificarStockBloqueado(product);
      return;
    }
    final selectedPres = presentacion ??
        (product.presentaciones.isNotEmpty
            ? product.presentaciones.first
            : Presentacion.unit);
    CajaCarritoHelper.upsertItemCarrito(items, product, selectedPres, cantidad);
    _notificarYSincronizar();
  }

  void agregarProductoGenerico({String? nombre, double? precio}) {
    items.insert(
        0, CajaCarritoHelper.crearItemGenerico(nombre: nombre, precio: precio));
    _notificarYSincronizar();
  }

  void cargarDesdePedido(Pedido pedido) {
    setCliente(Cliente(nombre: pedido.clienteNombre, documento: ''));
    CajaCarritoHelper.cargarItemsDesdePedido(
        _carritos[_carritoActivoIndex], pedido);
    attachOrderLink(
      orderId: pedido.id,
      fotoUrl: pedido.fotosUrls.isNotEmpty ? pedido.fotosUrls.first : null,
    );
    _notificarYSincronizar();
  }

  Future<void> actualizarCantidad(int index, int delta) async {
    if (index < 0 || index >= items.length) return;
    if (delta > 0 && await _busqueda.bloquearPorStock(items[index].producto)) {
      _busqueda.notificarStockBloqueado(items[index].producto);
      return;
    }
    CajaCarritoHelper.aplicarDeltaCantidad(items, index, delta);
    _notificarYSincronizar();
  }

  /// Establece directamente la cantidad de un ítem del carrito activo.
  /// Si [nuevaCantidad] es menor o igual a 0, elimina el ítem.
  Future<void> establecerCantidad(int index, int nuevaCantidad) async {
    if (index < 0 || index >= items.length) return;
    if (nuevaCantidad <= 0) {
      await eliminarItem(index);
      return;
    }
    if (nuevaCantidad > items[index].cantidad &&
        await _busqueda.bloquearPorStock(items[index].producto)) {
      _busqueda.notificarStockBloqueado(items[index].producto);
      return;
    }
    items[index].cantidad = nuevaCantidad;
    CajaCarritoHelper.aplicarReglaVolumen(items, index);
    _notificarYSincronizar();
  }

  void setPrecioManual(int index, double precio) {
    if (index < 0 || index >= items.length) return;
    final previo = items[index].precioActual;
    items[index].setPriceOverride(precio);
    _notificarYSincronizar();
    if (precio < previo) {
      unawaited(CajaCarritoHelper.logAudit('DESCUENTO_MANUAL',
          detalle: '${items[index].producto.nombre}: $previo -> $precio'));
    }
  }

  void toggleMayorista(int index) => setTipoPrecio(index, 'WHOLESALE');

  void setTipoPrecio(int index, String tipo) {
    if (CajaCarritoHelper.cambiarTipoPrecio(items, index, tipo)) {
      _notificarYSincronizar();
    }
  }

  Future<void> eliminarItem(int index) async {
    if (index < 0 || index >= items.length) return;
    final removed = items.removeAt(index);
    _notificarYSincronizar();
    unawaited(CajaCarritoHelper.logAudit('ELIMINAR_ITEM',
        detalle: '${removed.producto.nombre} x${removed.cantidad}'));
  }

  void editarItemGenerico(int index, String nuevoNombre, double nuevoPrecio) {
    if (CajaCarritoHelper.editarItemGenerico(
        items, index, nuevoNombre, nuevoPrecio)) {
      _notificarYSincronizar();
    }
  }

  void vaciarCarrito() {
    _carritos[_carritoActivoIndex].clear();
    _clientes[_carritoActivoIndex] = null;
    _orderListId = null;
    _orderFotoUrl = null;
    _notificarYSincronizar();
  }

  // ── MOTOR FINANCIERO, PAGO Y COBRO ──────────────────────────────────────────
  double get totalCobrar => _pago.totalCobrar(items);
  double get operacionGravada => _pago.desglose(items).operacionGravada;
  double get igv => _pago.desglose(items).igv;
  int get cantidadArticulos => _pago.cantidadArticulos(items);
  MetodoPago get metodoPago => _pago.metodoPago;
  double get montoRecibido => _pago.montoRecibido;
  double get vuelto => _pago.vuelto(items);
  double? get vueltoCalculado => _pago.vueltoCalculado(items);
  bool get canCheckout =>
      _pago.canCheckout(items, cobroHabilitado: cobroHabilitado);

  void setMetodoPago(MetodoPago metodo) {
    _pago.setMetodoPago(metodo, items);
    notifyListeners();
  }

  void setMontoRecibido(double monto) {
    _pago.montoRecibido = monto;
    notifyListeners();
  }

  void setPaymentEventId(String? id) {
    _paymentEventId = id;
  }

  void attachOrderLink({String? orderId, String? fotoUrl}) {
    _orderListId = orderId;
    _orderFotoUrl = fotoUrl;
    notifyListeners();
  }

  void clearOrderLink() {
    _orderListId = null;
    _orderFotoUrl = null;
    notifyListeners();
  }

  Future<Venta?> procesarVenta({
    TipoComprobante tipo = TipoComprobante.boleta,
    String? docCliente,
    String? nombreCliente,
  }) async {
    if (!canCheckout) return null;
    final paymentEventId = _paymentEventId;
    _paymentEventId = null;
    return _cobro.procesarVenta(
      items: items,
      totalCobrar: totalCobrar,
      operacionGravada: operacionGravada,
      igv: igv,
      metodoPago: _pago.metodoPago,
      montoRecibido: _pago.montoRecibido,
      vuelto: vuelto,
      tipo: tipo,
      docCliente: docCliente,
      nombreCliente: nombreCliente,
      direccionCliente: clienteActivo?.direccion,
      orderListId: _orderListId,
      paymentEventId: paymentEventId,
    );
  }

  void finalizarVentaYLimpiar() {
    vaciarCarrito();
    _pago.reset();
    _paymentEventId = null;
    clearOrderLink();
    notifyListeners();
  }

  Future<List<Venta>> obtenerUltimosTickets({int limit = 30}) =>
      _cobro.obtenerUltimosTickets(limit: limit);

  static List<Venta> mapRowsToVentas(List<Map<String, dynamic>> rows,
          {double ivaRate = 0.18}) =>
      CajaCobroOrchestrator.mapRowsToVentas(rows, ivaRate: ivaRate);
}
