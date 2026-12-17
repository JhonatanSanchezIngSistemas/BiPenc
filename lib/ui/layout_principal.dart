import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../servicios/servicio_actualizacion.dart';
import '../servicios/servicio_backend.dart';
import '../servicios/servicio_impresion.dart';
import 'componentes/menu_lateral.dart';
import 'comun/adaptabilidad.dart';
import 'diseno/componentes_base.dart';
import 'diseno/tokens.dart';
import 'modales/dialogo_actualizacion.dart';

/// Contenedor principal de la aplicación con AppBar corporativo, Drawer lateral
/// y barra de navegación inferior en dispositivos móviles.
class LayoutPrincipal extends StatefulWidget {
  final Widget child;
  const LayoutPrincipal({super.key, required this.child});

  @override
  State<LayoutPrincipal> createState() => _LayoutPrincipalState();
}

class _LayoutPrincipalState extends State<LayoutPrincipal> {
  static bool _otaCheckedThisRun = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  StreamSubscription<bool>? _btSub;
  bool _isOnline = true;
  bool _isPrinterReady = false;

  @override
  void initState() {
    super.initState();
    _initStatusListeners();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdates();
    });
  }

  void _initStatusListeners() {
    _isPrinterReady = ServicioImpresion().estaConectado;
    _btSub = ServicioImpresion().connectionStream.listen((connected) {
      if (mounted) setState(() => _isPrinterReady = connected);
    });

    Connectivity().checkConnectivity().then((results) {
      if (mounted) {
        setState(() => _isOnline = !results.contains(ConnectivityResult.none));
      }
    }).catchError((Object e) {
      debugPrint('Error leyendo conectividad inicial: $e');
    });

    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      if (mounted) {
        setState(() => _isOnline = !results.contains(ConnectivityResult.none));
      }
    });
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _btSub?.cancel();
    super.dispose();
  }

  Future<void> _checkForUpdates() async {
    try {
      if (!_otaCheckedThisRun) {
        _otaCheckedThisRun = true;
        final info = await ServicioActualizacion().checkForUpdate();
        if (info != null && mounted) {
          await showDialog<void>(
            context: context,
            barrierDismissible: !info.obligatoria,
            builder: (_) => DialogoActualizacion(info: info),
          );
          return;
        }
      }

      final minVersion = await ServicioBackend.obtenerVersionMinima();
      if (minVersion == null) return;

      final packageInfo = await PackageInfo.fromPlatform();
      if (_isVersionLower(packageInfo.version, minVersion) && mounted) {
        _showUpdateBanner();
      }
    } catch (e) {
      debugPrint('Error en update checker: $e');
    }
  }

  bool _isVersionLower(String current, String min) {
    try {
      final c = current.split('.').map(int.parse).toList();
      final m = min.split('.').map(int.parse).toList();
      for (int i = 0; i < m.length; i++) {
        if (i >= c.length) return true;
        if (c[i] < m[i]) return true;
        if (c[i] > m[i]) return false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  void _showUpdateBanner() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.system_update_alt, color: Colors.white),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Actualización crítica disponible.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.indigo,
        duration: Duration(days: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _resolveTitle(String location) {
    if (location == '/') return 'Inicio';
    if (location.startsWith('/pos')) return 'Caja (POS)';
    if (location.startsWith('/pedidos')) return 'Pedidos';
    if (location.startsWith('/inventario')) return 'Inventario';
    if (location.startsWith('/cierre_caja')) return 'Cierre de Caja';
    if (location.startsWith('/admin')) return 'Administración';
    if (location.startsWith('/boletas')) return 'Reportes';
    if (location.startsWith('/settings') || location.startsWith('/config')) {
      return 'Ajustes';
    }
    return 'BiPenc';
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    final title = _resolveTitle(location);

    if (context.esEscritorio) {
      return _buildDesktopScaffold(title);
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: TokensColor.fondo,
      appBar: _buildMobileAppBar(title),
      drawer: const Drawer(child: MenuLateral()),
      body: widget.child,
      bottomNavigationBar: _BarraNavegacionInferior(
        location: location,
        onOpenMore: () => _scaffoldKey.currentState?.openDrawer(),
      ),
    );
  }

  Widget _buildDesktopScaffold(String title) {
    return Scaffold(
      backgroundColor: TokensColor.fondo,
      body: Row(
        children: [
          const MenuLateral(isPermanent: true),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(
                    horizontal: TokensEspacio.lg,
                  ),
                  decoration: const BoxDecoration(
                    color: TokensColor.superficie,
                    border: Border(
                      bottom: BorderSide(color: TokensColor.borde),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(title, style: TokensTipografia.titulo),
                      Row(
                        children: [
                          InsigniaBiPenc(
                            texto: _isOnline ? 'Online / Local DB' : 'Offline',
                            icono: Icons.circle,
                            color: _isOnline
                                ? TokensColor.exito
                                : TokensColor.error,
                          ),
                          const SizedBox(width: TokensEspacio.md),
                          IconButton(
                            icon: const Icon(
                              Icons.notifications_none_rounded,
                              color: TokensColor.textoSecundario,
                              size: TokensIcono.md,
                            ),
                            onPressed: () {},
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(child: widget.child),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildMobileAppBar(String title) {
    return AppBar(
      toolbarHeight: 64,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: TokensColor.superficie,
      automaticallyImplyLeading: false,
      titleSpacing: 16,
      shape: const Border(
        bottom: BorderSide(color: TokensColor.borde, width: 1),
      ),
      title: Row(
        children: [
          InkWell(
            onTap: () => _scaffoldKey.currentState?.openDrawer(),
            borderRadius: TokensRadio.md,
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: TokensColor.fondo,
                borderRadius: TokensRadio.md,
              ),
              child: const Icon(
                Icons.menu_rounded,
                color: TokensColor.primario,
                size: TokensIcono.lg,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'OmniRetail Suite',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: TokensColor.textoSecundario,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: TokensColor.textoPrimario,
                    letterSpacing: -0.3,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _ChipEstadoAppBar(
            label: _isOnline ? 'Online' : 'Offline',
            icon: Icons.circle,
            iconSize: 8,
            bgColor: _isOnline
                ? TokensColor.exitoContenedor
                : TokensColor.errorContenedor,
            fgColor: _isOnline
                ? TokensColor.exitoTexto
                : TokensColor.errorTexto,
          ),
          const SizedBox(width: 6),
          _ChipEstadoAppBar(
            label: '80mm',
            icon: Icons.print_outlined,
            iconSize: 13,
            bgColor: _isPrinterReady
                ? TokensColor.primarioContenedor
                : TokensColor.superficieElevada,
            fgColor: _isPrinterReady
                ? TokensColor.primario
                : TokensColor.textoMuted,
          ),
        ],
      ),
    );
  }
}

class _ChipEstadoAppBar extends StatelessWidget {
  final String label;
  final IconData icon;
  final double iconSize;
  final Color bgColor;
  final Color fgColor;

  const _ChipEstadoAppBar({
    required this.label,
    required this.icon,
    required this.iconSize,
    required this.bgColor,
    required this.fgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: TokensRadio.pildora,
        border: Border.all(color: fgColor.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: fgColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fgColor,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _BarraNavegacionInferior extends StatelessWidget {
  final String location;
  final VoidCallback onOpenMore;

  const _BarraNavegacionInferior({
    required this.location,
    required this.onOpenMore,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: TokensColor.superficie,
        border: Border(top: BorderSide(color: TokensColor.borde, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              _ItemNavInferior(
                label: 'Inicio',
                icon: Icons.home_outlined,
                activeIcon: Icons.home,
                isActive: location == '/',
                onTap: () => context.go('/'),
              ),
              _ItemNavInferior(
                label: 'Caja',
                icon: Icons.point_of_sale_outlined,
                activeIcon: Icons.point_of_sale,
                isActive: location.startsWith('/pos'),
                onTap: () => context.go('/pos'),
              ),
              _ItemNavInferior(
                label: 'Inventario',
                icon: Icons.inventory_2_outlined,
                activeIcon: Icons.inventory_2,
                isActive: location.startsWith('/inventario'),
                onTap: () => context.go('/inventario'),
              ),
              _ItemNavInferior(
                label: 'Pedidos',
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long,
                isActive: location.startsWith('/pedidos'),
                onTap: () => context.go('/pedidos'),
              ),
              _ItemNavInferior(
                label: 'Más',
                icon: Icons.more_horiz_rounded,
                activeIcon: Icons.more_horiz_rounded,
                isActive: false,
                onTap: onOpenMore,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemNavInferior extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool isActive;
  final VoidCallback onTap;

  const _ItemNavInferior({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fgColor =
        isActive ? TokensColor.primario : TokensColor.textoSecundario;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 28,
              decoration: BoxDecoration(
                color: isActive
                    ? TokensColor.primarioContenedor
                    : Colors.transparent,
                borderRadius: TokensRadio.xs,
              ),
              child: Icon(
                isActive ? activeIcon : icon,
                size: 20,
                color: fgColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: fgColor,
                height: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
