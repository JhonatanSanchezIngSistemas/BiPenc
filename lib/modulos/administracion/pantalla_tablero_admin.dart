import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../servicios/servicio_configuracion.dart';
import '../../servicios/servicio_sesion.dart';
import '../../servicios/supabase/servicio_monitoreo.dart';
import '../../servicios/supabase/servicio_usuarios.dart';
import 'componentes/tab_aprobaciones_sunat.dart';
import 'componentes/tab_carritos.dart';
import 'componentes/tablero/contenedor_tab_usuarios_admin.dart';
import 'componentes/tablero/dialogo_sincronizacion_catalogo.dart';
import 'componentes/tablero/seccion_metricas_tablero_admin.dart';
import 'componentes/tablero/servicio_datos_tablero_admin.dart';

/// Tablero principal de administración con métricas, aprobaciones SUNAT,
/// gestión de usuarios y monitoreo de carritos en vivo.
class PantallaTableroAdmin extends StatefulWidget {
  /// Crea la pantalla del tablero de administración.
  const PantallaTableroAdmin({super.key});

  @override
  State<PantallaTableroAdmin> createState() => _PantallaTableroAdminState();
}

class _PantallaTableroAdminState extends State<PantallaTableroAdmin>
    with SingleTickerProviderStateMixin {
  static const Duration _metricsMinInterval = Duration(seconds: 15);

  final ServicioDatosTableroAdmin _datos = ServicioDatosTableroAdmin();
  late final TabController _tabController;
  late final bool _isAdmin;

  Timer? _metricsDebounce;
  bool _metricsInFlight = false;
  DateTime _lastMetricsFetch = DateTime.fromMillisecondsSinceEpoch(0);
  bool _liveCartsEnabled = false;
  int _pendientesSunatCount = 0;

  double _ventasNubeTotalHoy = 0;
  double _ventasNubeEfectivo = 0;
  double _ventasNubeYape = 0;
  bool _isLoadingMetricas = true;

  List<Map<String, dynamic>> _audits = [];
  List<Map<String, dynamic>> _usuariosGlobales = [];
  List<Map<String, dynamic>> _carritosLive = [];

  StreamSubscription? _usuariosSub;
  StreamSubscription? _carritosSub;

  @override
  void initState() {
    super.initState();
    _isAdmin = ServicioSesion().rol == RolesApp.admin;
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_handleTabChange);
    if (_isAdmin) {
      _loadInitialData();
      _startSmartSubscription(0);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    if (_isAdmin) {
      _cancelAllSubscriptions();
      _metricsDebounce?.cancel();
    }
    super.dispose();
  }

  void _handleTabChange() {
    if (!_tabController.indexIsChanging) {
      _startSmartSubscription(_tabController.index);
    }
  }

  void _startSmartSubscription(int index) {
    _cancelAllSubscriptions();
    switch (index) {
      case 0:
        _cargarMetricasNube(limitFrecuencia: true);
        break;
      case 1:
        _cargarConteoPendientesSunat();
        break;
      case 2:
        _subscribeUsuarios();
        break;
      case 3:
        _subscribeCarritos();
        break;
    }
  }

  void _cancelAllSubscriptions() {
    _usuariosSub?.cancel();
    _carritosSub?.cancel();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoadingMetricas = true);
    await _loadAll();
    if (mounted) setState(() => _isLoadingMetricas = false);
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _cargarMetricasNube(),
      _cargarAuditoria(),
      _cargarLiveCartsSetting(),
      _cargarConteoPendientesSunat(),
    ]);
  }

  Future<void> _cargarConteoPendientesSunat() async {
    final count = await _datos.cargarConteoPendientesSunat();
    if (mounted && count != null) {
      setState(() => _pendientesSunatCount = count);
    }
  }

  Future<void> _cargarLiveCartsSetting() async {
    final enabled = await _datos.cargarLiveCartsEnabled();
    if (mounted && enabled != null) {
      setState(() => _liveCartsEnabled = enabled);
    }
  }

  Future<void> _cargarAuditoria() async {
    _audits = await _datos.cargarAuditoriaLocal(limit: 50);
  }

  void _subscribeUsuarios() {
    _usuariosSub = ServicioUsuariosSupabase.streamUsuarios().listen((data) {
      if (!mounted) return;
      setState(() => _usuariosGlobales = data);
    });
  }

  void _subscribeCarritos() {
    if (!_liveCartsEnabled) {
      if (mounted) setState(() => _carritosLive = []);
      return;
    }
    _carritosSub = ServicioMonitoreoSupabase.streamCarritosEnVivo().listen((
      data,
    ) {
      if (!mounted) return;
      setState(() => _carritosLive = data);
    });
  }

  Future<void> _cargarMetricasNube({bool limitFrecuencia = false}) async {
    if (_metricsInFlight) return;
    if (limitFrecuencia && _posponerPorFrecuencia()) return;
    _metricsInFlight = true;
    _lastMetricsFetch = DateTime.now();
    try {
      final resumen = await _datos.cargarResumenVentasHoy();
      if (!mounted || resumen == null) return;
      setState(() {
        _ventasNubeTotalHoy = resumen.total;
        _ventasNubeEfectivo = resumen.efectivo;
        _ventasNubeYape = resumen.yape;
      });
    } finally {
      _metricsInFlight = false;
    }
  }

  bool _posponerPorFrecuencia() {
    final elapsed = DateTime.now().difference(_lastMetricsFetch);
    if (elapsed >= _metricsMinInterval) return false;
    _metricsDebounce?.cancel();
    _metricsDebounce = Timer(_metricsMinInterval - elapsed, () {
      if (mounted) _cargarMetricasNube();
    });
    return true;
  }

  Future<void> _onToggleCarritos(bool value) async {
    await ServicioConfiguracion.setLiveCartsEnabled(value);
    if (!mounted) return;
    setState(() {
      _liveCartsEnabled = value;
      if (!value) _carritosLive = [];
    });
    if (value) {
      _subscribeCarritos();
    } else {
      _carritosSub?.cancel();
      _carritosSub = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (!_isAdmin) return _construirAccesoRestringido(cs);
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: _construirAppBar(cs),
      body: _construirCuerpoTabs(cs),
    );
  }

  Widget _construirAccesoRestringido(ColorScheme cs) {
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: Text(
          'Acceso restringido',
          style: TextStyle(color: cs.onSurface),
        ),
        backgroundColor: cs.surfaceContainerLow,
        iconTheme: IconThemeData(color: cs.onSurface),
      ),
      body: Center(
        child: Text(
          'Solo administradores pueden acceder a este panel.',
          style: TextStyle(color: cs.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  PreferredSizeWidget _construirAppBar(ColorScheme cs) {
    return AppBar(
      title: Text(
        'Comando Súper-Admin',
        style: TextStyle(fontWeight: FontWeight.bold, color: cs.primary),
      ),
      backgroundColor: cs.surfaceContainerLow,
      iconTheme: IconThemeData(color: cs.primary),
      bottom: _construirTabBar(cs),
      actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
      ],
    );
  }

  TabBar _construirTabBar(ColorScheme cs) {
    return TabBar(
      controller: _tabController,
      indicatorColor: cs.primary,
      labelColor: cs.primary,
      unselectedLabelColor: cs.onSurfaceVariant,
      tabs: [
        const Tab(icon: Icon(Icons.bar_chart), text: 'Métricas'),
        Tab(
          icon: Badge(
            isLabelVisible: _pendientesSunatCount > 0,
            label: Text(
              '$_pendientesSunatCount',
              style: const TextStyle(
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            backgroundColor: cs.error,
            child: const Icon(Icons.verified_outlined),
          ),
          text: 'Aprobaciones SUNAT',
        ),
        const Tab(icon: Icon(Icons.manage_accounts), text: 'Usuarios'),
        const Tab(icon: Icon(Icons.shopping_cart_outlined), text: 'Carritos'),
      ],
    );
  }

  Widget _construirCuerpoTabs(ColorScheme cs) {
    return TabBarView(
      controller: _tabController,
      children: [
        SeccionMetricasTableroAdmin(
          isLoading: _isLoadingMetricas,
          totalHoy: _ventasNubeTotalHoy,
          efectivo: _ventasNubeEfectivo,
          yape: _ventasNubeYape,
          audits: _audits,
          onRefresh: _loadAll,
          onEditarPrecios: () => context.push('/inventario'),
          onSincronizarCatalogo: () =>
              mostrarDialogoSincronizacionCatalogo(context, cs),
        ),
        TabAprobacionesSunat(
          onCountChanged: (count) {
            if (mounted && _pendientesSunatCount != count) {
              setState(() => _pendientesSunatCount = count);
            }
          },
        ),
        ContenedorTabUsuariosAdmin(usuarios: _usuariosGlobales),
        TabCarritos(
          carritos: _carritosLive,
          enabled: _liveCartsEnabled,
          onToggle: _onToggleCarritos,
        ),
      ],
    );
  }
}
