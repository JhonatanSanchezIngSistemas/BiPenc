import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:bipenc/ui/modales/modal_escaner.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import '../../servicios/servicio_pdf.dart';
import 'package:bipenc/ui/modales/modal_detalle_producto.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../servicios/servicio_despacho.dart';
import 'componentes/seccion_escaneo.dart';
import 'componentes/resumen_carrito.dart';
import 'componentes/resolvedor_conflicto_producto.dart';
import 'componentes/hoja_vincular_codigo.dart';
import 'componentes/encabezado_caja.dart';
import 'componentes/barra_inferior_caja.dart';
import 'componentes/panel_cobro.dart';
import 'componentes/superposicion_pedido.dart';
import '../../ui/diseno/tokens.dart';

class PantallaCaja extends StatefulWidget {
  final String? orderId;
  final String? orderFotoUrl;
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
      final pos = context.read<ProveedorCaja>();
      pos.attachOrderLink(orderId: widget.orderId, fotoUrl: widget.orderFotoUrl);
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
    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (_) {
      return;
    }
    if (user == null) return;

    final prefs = await SharedPreferences.getInstance();
    final key = 'welcome_pending_${user.id}';
    final pending = prefs.getBool(key) ?? false;
    if (!pending || !mounted) return;

    final perfil = await ServicioSesion().obtenerPerfil(forceRefresh: true);
    final nombre = (perfil?.nombre.trim().isNotEmpty == true)
        ? perfil!.nombre.trim()
        : (user.email?.split('@').first ?? 'Usuario');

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
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      _buscar(query, pos);
    });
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

  void _onRafagaDetect(BarcodeCapture capture, ProveedorCaja pos) async {
    if (!_modoEscaneoContinuo) return;
    if (capture.barcodes.isEmpty) return;
    final code = capture.barcodes.first.rawValue;
    if (code == null) return;

    final now = DateTime.now();
    if (_ultimoScanCode == code &&
        _ultimoScanTs != null &&
        now.difference(_ultimoScanTs!) < _rafagaCooldown) {
      return;
    }
    _ultimoScanCode = code;
    _ultimoScanTs = now;

    final productos = await pos.buscarPorCodigoAmbiguo(code);
    if (!mounted) return;

    if (productos.length == 1) {
      // Caso normal: un único match
      pos.agregarProducto(productos.first);
      HapticFeedback.lightImpact();
      SystemSound.play(SystemSoundType.click);
    } else if (productos.length > 1) {
      // Pausa ráfaga para mostrar el selector
      _rafagaController.stop();
      final seleccionado = await showResolvedorConflictoProducto(
        context,
        codigo: code,
        productos: productos,
      );
      if (!mounted) return;
      if (seleccionado != null) {
        pos.agregarProducto(seleccionado);
        HapticFeedback.lightImpact();
      }
      // Reanudar ráfaga
      if (_modoEscaneoContinuo) _rafagaController.start();
    } else {
      // No encontrado → snackbar con opción de vincular
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No encontrado: $code'),
        backgroundColor: TokensColor.advertencia,
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'Vincular',
          textColor: Colors.white,
          onPressed: () async {
            _rafagaController.stop();
            if (!mounted) return;
            await showHojaVincularCodigo(context, pos: pos, codigoBarras: code);
            if (_modoEscaneoContinuo && mounted) _rafagaController.start();
          },
        ),
      ));
    }
  }

  Future<void> _iniciarEscaneoSimple(ProveedorCaja pos) async {
    RegistroApp.info('Botón Escanear código', tag: 'UX_ACCION');
    final code = await openScanner(context, title: 'Escanear Producto');
    if (code == null || !mounted) return;

    final productos = await pos.buscarPorCodigoAmbiguo(code);
    if (!mounted) return;

    if (productos.length == 1) {
      // Caso normal: producto único
      pos.agregarProducto(productos.first);
      return;
    } else if (productos.length > 1) {
      // Conflicto: varios productos con el mismo código
      final seleccionado = await showResolvedorConflictoProducto(
        context,
        codigo: code,
        productos: productos,
      );
      if (!mounted) return;
      if (seleccionado != null) pos.agregarProducto(seleccionado);
      return;
    }

    // Código desconocido → ofrecer vincular o crear
    if (!mounted) return;
    final cs = Theme.of(context).colorScheme;
    final accion = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cs.surface,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          const Icon(Icons.search_off, color: TokensColor.advertencia),
          const SizedBox(width: 8),
          Text('Producto no encontrado',
              style: TextStyle(color: cs.onSurface, fontSize: 16)),
        ]),
        content: Text(
          'No se encontró ningún producto con el código:\n\n"$code"',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: Text('Cancelar',
                style: TextStyle(color: cs.onSurfaceVariant)),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(ctx, 'vincular'),
            icon: Icon(Icons.link, size: 16, color: cs.primary),
            label: Text('Vincular a existente',
                style: TextStyle(color: cs.primary)),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
            ),
            onPressed: () => Navigator.pop(ctx, 'crear'),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Crear nuevo'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (accion == 'vincular') {
      await showHojaVincularCodigo(context, pos: pos, codigoBarras: code);
    } else if (accion == 'crear') {
      final agregado = await context.push<bool>('/inventario/nuevo',
          extra: {'initialSku': code});
      if (!mounted) return;
      if (agregado == true) {
        final nuevo = await pos.buscarProducto(code);
        if (nuevo != null) pos.agregarProducto(nuevo);
      }
    }
  }

  void _activarModoRafaga(ProveedorCaja pos) {
    if (!_modoEscaneoContinuo) {
      setState(() => _modoEscaneoContinuo = true);
      _rafagaController.start();
    }
    final cs = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Modo Ráfaga activo'),
      backgroundColor: cs.primary,
      duration: const Duration(milliseconds: 1200),
    ));
  }

  Future<void> _abrirConsultaRapida(ProveedorCaja pos) async {
    if (!mounted) return;
    final cs = Theme.of(context).colorScheme;
    final buscadorCtrl = TextEditingController();
    Producto? producto;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> fetch(String q) async {
            final res = await pos.buscarProducto(q);
            setModalState(() => producto = res);
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              left: 16,
              right: 16,
              top: 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: cs.outline,
                        borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: buscadorCtrl,
                        style: TextStyle(color: cs.onSurface),
                        decoration: InputDecoration(
                          hintText: 'Buscar por código o nombre',
                          hintStyle: TextStyle(color: cs.onSurfaceVariant),
                          prefixIcon:
                              Icon(Icons.search, color: cs.primary),
                          filled: true,
                          fillColor: cs.surfaceContainerHighest,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: cs.outline)),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: cs.outline)),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: cs.primary, width: 1.5)),
                        ),
                        onSubmitted: fetch,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.qr_code_scanner, color: cs.primary),
                      onPressed: () async {
                        final code = await openScanner(context,
                            title: 'Consulta rápida');
                        if (code != null) {
                          buscadorCtrl.text = code;
                          await fetch(code);
                        }
                      },
                    )
                  ],
                ),
                const SizedBox(height: 12),
                if (producto != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cs.outline)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(producto!.nombre,
                            style: TextStyle(
                                color: cs.onSurface,
                                fontWeight: FontWeight.bold,
                                fontSize: 16)),
                        const SizedBox(height: 4),
                        Text(producto!.presentaciones.first.name,
                            style: TextStyle(
                                color: cs.onSurfaceVariant, fontSize: 12)),
                        const SizedBox(height: 6),
                        Text(
                            'Precio: S/.${producto!.precioBase.toStringAsFixed(2)}',
                            style: TextStyle(
                                color: cs.primary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  )
                else
                  Text('Busca o escanea para ver precio rápido',
                      style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _agregarGenericoDialog(ProveedorCaja pos) async {
    if (!mounted) return;
    RegistroApp.info('Abrir diálogo producto rápido', tag: 'UX_ACCION');
    final datos =
        await showDialog<({String nombre, int cantidad, double precio})>(
      context: context,
      builder: (_) => const _DialogoAgregarGenerico(),
    );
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
        final isAdmin =
            context.watch<ServicioSesion>().rol == RolesApp.admin;
        if (_modoEscaneoContinuo) {
          return Scaffold(
            backgroundColor: theme.scaffoldBackgroundColor,
            body: _buildRafagaLayout(pos),
            bottomNavigationBar: BarraInferiorCaja(
              pos: pos,
              onCobrar: () => _iniciarCobro(context, pos),
            ),
          );
        }

        return LayoutBuilder(
          builder: (ctx, constraints) {
            if (constraints.maxWidth >= 800) {
              return _buildSplitLayout(pos, isAdmin);
            }
            return _buildMovilLayout(pos, isAdmin);
          },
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
      onEscanear: () => _iniciarEscaneoSimple(pos),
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
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ModalDetalleProducto(
        producto: p,
        onAddWithPresentation: (pres) => pos.agregarProducto(p, presentacion: pres),
        onApplyManualPrice: (precio) async {
          await pos.agregarProducto(
            p,
            presentacion: p.presentaciones.isNotEmpty ? p.presentaciones.first : null,
          );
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
              _buildSeccionEscaneo(
                pos,
                autofocus: true,
                onCerrar: _cerrarBusqueda,
              ),
              Divider(height: 1, color: cs.outline, indent: 12, endIndent: 12),
            ],
            Expanded(
              child: ResumenCarrito(
                pos: pos,
                onScanProduct: () => _iniciarEscaneoSimple(pos),
                onAgregarProductoRapido: () => _agregarGenericoDialog(pos),
                onAbrirBusqueda: _abrirBusqueda,
              ),
            ),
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
                    Expanded(
                      child: ResumenCarrito(
                        pos: pos,
                        onScanProduct: () => _iniciarEscaneoSimple(pos),
                        onAgregarProductoRapido: () =>
                            _agregarGenericoDialog(pos),
                        onAbrirBusqueda: _abrirBusqueda,
                      ),
                    ),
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

  Widget _buildEncabezado(
    ProveedorCaja pos,
    bool isAdmin, {
    required bool mostrarToggleBusqueda,
  }) {
    return EncabezadoCaja(
      pos: pos,
      isAdmin: isAdmin,
      onEscaneoSimple: () => _iniciarEscaneoSimple(pos),
      onModoRafaga: () => _activarModoRafaga(pos),
      onRayito: () => _abrirConsultaRapida(pos),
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
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => PanelCobro(pos: pos),
    );

    if (venta != null && mounted) {
      _manejarPostVenta(venta, pos);
    }
  }

  Future<void> _manejarPostVenta(Venta venta, ProveedorCaja pos) async {
    try {
      if (venta.estadoSunat == 'pendiente_aprobacion') {
        await _mostrarDialogoPendienteAprobacion(venta);
        if (!mounted) return;
        await ServicioDespacho().preguntarYAbrirPicking(context, venta);
        pos.finalizarVentaYLimpiar();
        if (mounted && _modoEscaneoContinuo) {
          setState(() => _modoEscaneoContinuo = false);
        }
        return;
      }

      final turnoEstado = pos.cajaOmitida ? 'Inventario' : 'Abierto';
      String mensajeLargo = 'Total: S/.${venta.total.toStringAsFixed(2)}\n\n';
      if (venta.synced) {
        mensajeLargo += 'Sincronizado con servidor\n';
      } else {
        mensajeLargo +=
            'Guardado localmente (sin internet)\nSincronizará automáticamente cuando haya conexión\n';
      }
      mensajeLargo += '¿Imprimir comprobante ahora?';

      if (!mounted) return;

      final cs = Theme.of(context).colorScheme;
      final accion = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: cs.surface,
          shape: const RoundedRectangleBorder(
              borderRadius: TokensRadio.lg),
          title: Row(children: [
            Icon(venta.synced ? Icons.check_circle_rounded : Icons.cloud_off_rounded,
                color: venta.synced ? TokensColor.exito : TokensColor.advertencia),
            const SizedBox(width: TokensEspacio.sm),
            Text(venta.synced ? 'Venta Guardada' : 'Guardado Offline',
                style: TokensTipografia.titulo.copyWith(color: cs.onSurface)),
          ]),
          content: Text(
            mensajeLargo,
            style: TokensTipografia.cuerpoSecundario
                .copyWith(color: cs.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              onPressed: () {
                RegistroApp.info('Botón Omitir post-venta', tag: 'UX_ACCION');
                Navigator.pop(ctx, 'skip');
              },
              child: Text('OMITIR',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cs.surfaceContainerHighest,
                foregroundColor: cs.onSurface,
              ),
              onPressed: () {
                RegistroApp.info('Botón PDF post-venta', tag: 'UX_ACCION');
                Navigator.pop(ctx, 'pdf');
              },
              icon: const Icon(Icons.picture_as_pdf, size: 18),
              label: const Text('PDF'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
              ),
              onPressed: () {
                RegistroApp.info('Botón Imprimir post-venta', tag: 'UX_ACCION');
                Navigator.pop(ctx, 'thermal');
              },
              icon: const Icon(Icons.print, size: 18),
              label: const Text('IMPRIMIR'),
            ),
          ],
        ),
      );

      if (accion == 'thermal' && mounted) {
        final impreso = await ServicioImpresion()
            .imprimirComprobante(venta, turnoEstado: turnoEstado);
        if (!impreso && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(children: [
                Icon(Icons.print_disabled, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                    child:
                        Text('Impresora no conectada. La venta fue guardada.')),
              ]),
              backgroundColor: TokensColor.advertencia,
              duration: Duration(seconds: 4),
            ),
          );
        }
      } else if (accion == 'pdf' && mounted) {
        try {
          final tasa = await ServicioConfiguracion.obtenerIGVActual();
          final vendedorAlias = await ServicioImpresion.obtenerAliasVendedor();
          final pdf = await ServicioPdf.generateVentaPdf(
            items: venta.items,
            total: venta.total,
            vendedor: vendedorAlias,
            correlativo: venta.id,
            cliente: venta.nombreCliente,
            dniRuc: venta.documentoCliente,
            tipo: venta.tipoComprobante == TipoComprobante.factura
                ? 'FACTURA ELECTRÓNICA'
                : 'BOLETA ELECTRÓNICA',
            metodoPago: venta.metodoPago.name,
            montoRecibido: venta.montoRecibido,
            vuelto: venta.vuelto,
            tasaIgv: tasa,
            subtotalSinIgv: venta.operacionGravada,
            igvValue: venta.igv,
          );
          await ServicioPdf.shareVentaPdf(pdf);
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('No se pudo generar PDF: $e'),
                backgroundColor: TokensColor.error,
              ),
            );
          }
        }
      }

      if (!mounted) return;

      // PASO 3: Preguntar por Picking
      await ServicioDespacho().preguntarYAbrirPicking(context, venta);

      // PASO 4: Limpiar carrito
      pos.finalizarVentaYLimpiar();
      if (mounted && _modoEscaneoContinuo) {
        setState(() => _modoEscaneoContinuo = false);
      }
    } catch (e) {
      RegistroApp.error('Error post-venta en UI', tag: 'POS', error: e);
    }
  }

  /// Muestra aviso sobrio cuando el comprobante quedó pendiente de aprobación Admin.
  Future<void> _mostrarDialogoPendienteAprobacion(Venta venta) async {
    if (!mounted) return;
    RegistroApp.info(
      'Aviso venta pendiente aprobación: ${venta.correlativo ?? venta.id}',
      tag: 'UX_ACCION',
    );
    final cs = Theme.of(context).colorScheme;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cs.surface,
        shape: const RoundedRectangleBorder(borderRadius: TokensRadio.lg),
        title: Row(
          children: [
            Icon(Icons.hourglass_top_rounded, color: cs.primary, size: 22),
            const SizedBox(width: TokensEspacio.sm),
            Expanded(
              child: Text(
                'Pendiente de aprobación',
                style: TokensTipografia.titulo.copyWith(color: cs.onSurface),
              ),
            ),
          ],
        ),
        content: Text(
          'Total: S/ ${venta.total.toStringAsFixed(2)}\n\n'
          'Venta registrada y enviada para aprobación del Administrador. '
          'El comprobante fiscal se habilitará cuando sea aprobado en Tablero Admin.',
          style: TokensTipografia.cuerpoSecundario.copyWith(
            color: cs.onSurfaceVariant,
          ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
            ),
            onPressed: () {
              RegistroApp.info(
                'Botón Entendido pendiente aprobación',
                tag: 'UX_ACCION',
              );
              Navigator.pop(ctx);
            },
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Widget _buildRafagaLayout(ProveedorCaja pos) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            flex: 4,
            child: Stack(
              children: [
                MobileScanner(
                  controller: _rafagaController,
                  onDetect: (capture) => _onRafagaDetect(capture, pos),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: FloatingActionButton(
                    mini: true,
                    backgroundColor: TokensColor.error,
                    foregroundColor: Colors.white,
                    heroTag: 'closeRafaga',
                    onPressed: () {
                      _rafagaController.stop();
                      setState(() => _modoEscaneoContinuo = false);
                    },
                    child: const Icon(Icons.close),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 6,
            child: Container(
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border(
                  top: BorderSide(color: cs.outline, width: 1),
                ),
              ),
              child: ResumenCarrito(
                pos: pos,
                onScanProduct: () => _iniciarEscaneoSimple(pos),
                onAgregarProductoRapido: () => _agregarGenericoDialog(pos),
                onAbrirBusqueda: () {
                  _rafagaController.stop();
                  setState(() {
                    _modoEscaneoContinuo = false;
                    _busquedaAbierta = true;
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogoAgregarGenerico extends StatefulWidget {
  const _DialogoAgregarGenerico();

  @override
  State<_DialogoAgregarGenerico> createState() =>
      _DialogoAgregarGenericoState();
}

class _DialogoAgregarGenericoState extends State<_DialogoAgregarGenerico> {
  final _nombreCtrl = TextEditingController(text: 'Producto rápido');
  final _cantidadCtrl = TextEditingController(text: '1');
  final _precioCtrl = TextEditingController(text: '1.00');

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _cantidadCtrl.dispose();
    _precioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Text('Producto rápido', style: TextStyle(color: cs.onSurface)),
      content: _buildCampos(cs),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _confirmar,
          child: const Text('Agregar'),
        ),
      ],
    );
  }

  Widget _buildCampos(ColorScheme cs) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _nombreCtrl,
          style: TextStyle(color: cs.onSurface),
          decoration: InputDecoration(
            labelText: 'Nombre',
            labelStyle: TextStyle(color: cs.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _cantidadCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(
            color: cs.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            labelText: 'Cantidad',
            labelStyle: TextStyle(color: cs.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _precioCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: TextStyle(
            color: cs.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            labelText: 'Precio',
            labelStyle: TextStyle(color: cs.onSurfaceVariant),
            prefixText: 'S/. ',
          ),
        ),
      ],
    );
  }

  void _confirmar() {
    final nombre = _nombreCtrl.text.trim();
    final cantRaw = int.tryParse(_cantidadCtrl.text.trim()) ?? 1;
    final precioRaw = double.tryParse(_precioCtrl.text.replaceAll(',', '.'));
    Navigator.pop(context, (
      nombre: nombre.isEmpty ? 'Producto rápido' : nombre,
      cantidad: cantRaw < 1 ? 1 : cantRaw,
      precio: (precioRaw != null && precioRaw > 0) ? precioRaw : 1.0,
    ));
  }
}
