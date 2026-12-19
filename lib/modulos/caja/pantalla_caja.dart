import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/ui/comun/adaptabilidad.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/ui/modales/modal_detalle_producto.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'componentes/asistente_escaneo_caja.dart';
import 'componentes/barra_inferior_caja.dart';
import 'componentes/dialogo_agregar_generico.dart';
import 'componentes/dialogos_post_venta.dart';
import 'componentes/encabezado_caja.dart';
import 'componentes/hoja_consulta_rapida.dart';
import 'componentes/panel_cobro.dart';
import 'componentes/resumen_carrito.dart';
import 'componentes/seccion_escaneo.dart';
import 'componentes/superposicion_pedido.dart';
import 'componentes/vista_rafaga_caja.dart';

/// Pantalla principal del módulo de Caja / Punto de Venta (POS).
class PantallaCaja extends StatefulWidget {
  /// Identificador opcional de pedido vinculado al cobro actual.
  final String? orderId;

  /// URL opcional de foto de referencia del pedido vinculado.
  final String? orderFotoUrl;

  /// Crea la pantalla de Caja opcionalmente enlazada a un pedido.
  const PantallaCaja({super.key, this.orderId, this.orderFotoUrl});

  @override
  State<PantallaCaja> createState() => _PantallaCajaState();
}

class _PantallaCajaState extends State<PantallaCaja> {
  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();
  List<Producto> _resultados = [];
  bool _buscando = false;
  bool _busquedaAbierta = false;
  Timer? _searchDebounce;
  bool _modoEscaneoContinuo = false;
  DateTime? _ultimoScanTs;
  String? _ultimoScanCode;
  final Duration _rafagaCooldown = const Duration(milliseconds: 1700);
  final MobileScannerController _rafagaController = MobileScannerController(
    detectionSpeed: DetectionSpeed.unrestricted,
    returnImage: false,
  );

  @override
  void initState() {
    super.initState();
    Future.microtask(_mostrarBienvenidaPrimeraVez);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProveedorCaja>().attachOrderLink(
            orderId: widget.orderId,
            fotoUrl: widget.orderFotoUrl,
          );
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    _rafagaController.dispose();
    _modoEscaneoContinuo = false;
    super.dispose();
  }

  Future<void> _mostrarBienvenidaPrimeraVez() async {
    String? userId;
    String userEmail;
    try {
      userId = ServicioBackend.usuarioActualId;
      userEmail = ServicioBackend.emailUsuarioActual;
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo obtener usuario para bienvenida',
        tag: 'POS',
        error: e,
        stackTrace: st,
      );
      return;
    }
    if (userId == null) return;

    final prefs = await SharedPreferences.getInstance();
    final key = 'welcome_pending_$userId';
    if (!(prefs.getBool(key) ?? false) || !mounted) return;

    final perfil = await ServicioSesion().obtenerPerfil(forceRefresh: true);
    final emailPrefijo = userEmail.split('@').first;
    final nombre = (perfil?.nombre.trim().isNotEmpty == true)
        ? perfil!.nombre.trim()
        : (emailPrefijo.isNotEmpty ? emailPrefijo : 'Usuario');
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Bienvenido a BiPenc, $nombre'),
        backgroundColor: TokensColor.exito,
        duration: const Duration(seconds: 3),
      ),
    );
    await prefs.setBool(key, false);
  }

  void _buscarDebounced(String query, ProveedorCaja pos) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 250),
      () => _buscar(query, pos),
    );
  }

  Future<void> _buscar(String query, ProveedorCaja pos) async {
    if (query.trim().isEmpty) {
      if (mounted) {
        setState(() {
          _resultados = [];
          _buscando = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _buscando = true);
    final res = await pos.buscarProductos(query);
    if (mounted) {
      setState(() {
        _resultados = res;
        _buscando = false;
      });
    }
  }

  void _onRafagaDetect(BarcodeCapture capture, ProveedorCaja pos) {
    if (!_modoEscaneoContinuo || capture.barcodes.isEmpty) return;
    final code = capture.barcodes.first.rawValue;
    if (code == null) return;

    final now = DateTime.now();
    final repetido = _ultimoScanCode == code &&
        _ultimoScanTs != null &&
        now.difference(_ultimoScanTs!) < _rafagaCooldown;
    if (repetido) return;
    _ultimoScanCode = code;
    _ultimoScanTs = now;

    unawaited(procesarCodigoRafagaCaja(
      context,
      code: code,
      pos: pos,
      controller: _rafagaController,
      isRafagaActiva: () => _modoEscaneoContinuo && mounted,
    ));
  }

  void _activarModoRafaga(ProveedorCaja pos) {
    if (!_modoEscaneoContinuo) {
      setState(() => _modoEscaneoContinuo = true);
      _rafagaController.start();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Modo Ráfaga activo'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        duration: const Duration(milliseconds: 1200),
      ),
    );
  }

  Future<void> _agregarGenericoDialog(ProveedorCaja pos) async {
    if (!mounted) return;
    RegistroApp.info('Abrir diálogo producto rápido', tag: 'UX_ACCION');
    final datos = await showDialogoAgregarGenerico(context);
    if (datos == null) return;
    pos.agregarProductoGenerico(nombre: datos.nombre, precio: datos.precio);
    if (datos.cantidad > 1) {
      await pos.establecerCantidad(0, datos.cantidad);
    }
    RegistroApp.info(
      'Producto rápido agregado: ${datos.nombre} x${datos.cantidad}',
      tag: 'UX_ACCION',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Consumer<ProveedorCaja>(
      builder: (context, pos, _) {
        final isAdmin = context.watch<ServicioSesion>().rol == RolesApp.admin;
        if (_modoEscaneoContinuo) {
          return Scaffold(
            backgroundColor: theme.scaffoldBackgroundColor,
            body: VistaRafagaCaja(
              pos: pos,
              controller: _rafagaController,
              onDetect: (c) => _onRafagaDetect(c, pos),
              onCerrarRafaga: () {
                _rafagaController.stop();
                setState(() => _modoEscaneoContinuo = false);
              },
              onScanProduct: () => iniciarEscaneoSimpleCaja(context, pos),
              onAgregarProductoRapido: () => _agregarGenericoDialog(pos),
              onAbrirBusqueda: () {
                _rafagaController.stop();
                setState(() {
                  _modoEscaneoContinuo = false;
                  _busquedaAbierta = true;
                });
              },
            ),
            bottomNavigationBar: BarraInferiorCaja(
              pos: pos,
              onCobrar: () => _iniciarCobro(context, pos),
            ),
          );
        }

        return LayoutBuilder(
          builder: (_, constraints) =>
              Adaptabilidad.esSplitPos(constraints.maxWidth)
                  ? _buildSplitLayout(pos, isAdmin)
                  : _buildMovilLayout(pos, isAdmin),
        );
      },
    );
  }

  Widget _buildSeccionEscaneo(
    ProveedorCaja pos, {
    bool expandirResultados = false,
    bool autofocus = false,
    VoidCallback? onCerrar,
  }) {
    return SeccionEscaneo(
      searchCtrl: _searchCtrl,
      focusNode: _searchFocusNode,
      autofocus: autofocus,
      buscando: _buscando,
      resultados: _resultados,
      expandirResultados: expandirResultados,
      onQueryChanged: (q) => _buscarDebounced(q, pos),
      onClear: () {
        _searchCtrl.clear();
        setState(() => _resultados = []);
      },
      onTapProducto: (p) {
        pos.agregarProducto(p);
        _searchCtrl.clear();
        setState(() => _resultados = []);
        HapticFeedback.lightImpact();
      },
      onDetalleProducto: (p) => _mostrarDetalleProducto(p, pos),
      onEscanear: () => iniciarEscaneoSimpleCaja(context, pos),
      onCerrar: onCerrar,
    );
  }

  void _toggleBusqueda() {
    if (_busquedaAbierta) {
      _cerrarBusqueda();
      return;
    }
    _abrirBusqueda();
  }

  void _abrirBusqueda() {
    RegistroApp.info('Abrir búsqueda POS', tag: 'UX_ACCION');
    if (MediaQuery.sizeOf(context).width >= 800) {
      _searchFocusNode.requestFocus();
      return;
    }
    setState(() => _busquedaAbierta = true);
  }

  void _cerrarBusqueda() {
    RegistroApp.info('Cerrar búsqueda POS', tag: 'UX_ACCION');
    _searchDebounce?.cancel();
    _searchCtrl.clear();
    setState(() {
      _resultados = [];
      _buscando = false;
      _busquedaAbierta = false;
    });
  }

  void _mostrarDetalleProducto(Producto p, ProveedorCaja pos) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ModalDetalleProducto(
        producto: p,
        onAddWithPresentation: (pres) =>
            pos.agregarProducto(p, presentacion: pres),
        onApplyManualPrice: (precio) async {
          final pres = p.presentaciones.isNotEmpty ? p.presentaciones.first : null;
          await pos.agregarProducto(p, presentacion: pres);
          if (pos.items.isNotEmpty) {
            pos.setPrecioManual(pos.items.length - 1, precio);
          }
        },
      ),
    );
  }

  Widget _buildMovilLayout(ProveedorCaja pos, bool isAdmin) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            if (pos.hasPedidoActivo && pos.orderFotoUrl != null)
              SuperposicionPedido(fotoUrl: pos.orderFotoUrl!),
            _buildEncabezado(pos, isAdmin, mostrarToggleBusqueda: true),
            if (_busquedaAbierta) ...[
              _buildSeccionEscaneo(pos, autofocus: true, onCerrar: _cerrarBusqueda),
              Divider(height: 1, color: cs.outline, indent: 12, endIndent: 12),
            ],
            Expanded(child: _buildResumenCarrito(pos)),
          ],
        ),
      ),
      bottomNavigationBar: BarraInferiorCaja(
        pos: pos,
        onCobrar: () => _iniciarCobro(context, pos),
      ),
    );
  }

  Widget _buildSplitLayout(ProveedorCaja pos, bool isAdmin) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Row(
          children: [
            Expanded(
              flex: 6,
              child: Column(
                children: [
                  if (pos.hasPedidoActivo && pos.orderFotoUrl != null)
                    SuperposicionPedido(fotoUrl: pos.orderFotoUrl!),
                  _buildEncabezado(pos, isAdmin, mostrarToggleBusqueda: false),
                  Expanded(
                    child: _buildSeccionEscaneo(pos, expandirResultados: true),
                  ),
                ],
              ),
            ),
            VerticalDivider(width: 1, color: cs.outline),
            Expanded(
              flex: 4,
              child: Container(
                margin: const EdgeInsets.all(10),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.outline),
                ),
                child: Column(
                  children: [
                    Expanded(child: _buildResumenCarrito(pos)),
                    BarraInferiorCaja(
                      pos: pos,
                      mostrarDesglose: true,
                      onCobrar: () => _iniciarCobro(context, pos),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResumenCarrito(ProveedorCaja pos) {
    return ResumenCarrito(
      pos: pos,
      onScanProduct: () => iniciarEscaneoSimpleCaja(context, pos),
      onAgregarProductoRapido: () => _agregarGenericoDialog(pos),
      onAbrirBusqueda: _abrirBusqueda,
    );
  }

  Widget _buildEncabezado(
    ProveedorCaja pos,
    bool isAdmin, {
    required bool mostrarToggleBusqueda,
  }) {
    return EncabezadoCaja(
      pos: pos,
      isAdmin: isAdmin,
      onEscaneoSimple: () => iniciarEscaneoSimpleCaja(context, pos),
      onModoRafaga: () => _activarModoRafaga(pos),
      onRayito: () => showHojaConsultaRapida(context, pos: pos),
      busquedaAbierta: _busquedaAbierta,
      onToggleBusqueda: mostrarToggleBusqueda ? _toggleBusqueda : null,
    );
  }

  Future<void> _iniciarCobro(BuildContext context, ProveedorCaja pos) async {
    if (!mounted) return;
    RegistroApp.info('Abrir modal Cobrar', tag: 'UX_ACCION');
    final cs = Theme.of(context).colorScheme;
    final venta = await showModalBottomSheet<Venta>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => PanelCobro(pos: pos),
    );
    if (venta == null || !mounted) return;
    await ejecutarFlujoPostVenta(
      this.context,
      venta: venta,
      pos: pos,
      onSalirModoRafaga: () {
        if (mounted && _modoEscaneoContinuo) {
          setState(() => _modoEscaneoContinuo = false);
        }
      },
    );
  }
}
