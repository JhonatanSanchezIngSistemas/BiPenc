import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../servicios/servicio_actualizacion.dart';
import '../servicios/servicio_backend.dart';
import '../servicios/servicio_impresion.dart';
import 'componentes/menu_lateral.dart';
import 'diseno/tokens.dart';
import 'modales/dialogo_actualizacion.dart';

/// Contenedor principal de la aplicación con navegación adaptativa:
/// sidebar permanente en Tablet/Laptop (`width >= 800`) y AppBar compacto +
/// barra inferior de 5 pestañas + Drawer en Celular (`width < 800`).
class LayoutPrincipal extends StatefulWidget {
  final Widget child;

  /// Crea el layout principal envolviendo la ruta activa.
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
    if (location.startsWith('/admin')) return 'Tablero Admin';
    if (location.startsWith('/boletas')) return 'Boletas y SUNAT';
    if (location.startsWith('/settings/profile')) return 'Mi Perfil';
    if (location.startsWith('/settings') || location.startsWith('/config')) {
      return 'Configuración';
    }
    return 'BiPenc';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final location = GoRouterState.of(context).uri.toString();
    final isWide = MediaQuery.sizeOf(context).width >= 800;

    if (isWide) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Row(
          children: [
            const MenuLateral(isPermanent: true),
            Expanded(child: widget.child),
          ],
        ),
      );
    }

    final title = _resolveTitle(location);
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: _buildMobileAppBar(context, title),
      drawer: const MenuLateral(),
      body: widget.child,
      bottomNavigationBar: _BarraNavegacionInferior(
        location: location,
        onOpenMore: () => _scaffoldKey.currentState?.openDrawer(),
      ),
    );
  }

  PreferredSizeWidget _buildMobileAppBar(BuildContext context, String title) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final onlineBg =
        isDark ? TokensColor.exito.withValues(alpha: 0.18) : TokensColor.exitoContenedor;
    final onlineFg = isDark ? const Color(0xFF4ADE80) : TokensColor.exitoTexto;
    final offlineBg = scheme.errorContainer;
    final offlineFg = scheme.error;

    return AppBar(
      toolbarHeight: 56,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: scheme.surface,
      automaticallyImplyLeading: false,
      titleSpacing: 12,
      shape: Border(
        bottom: BorderSide(color: scheme.outline.withValues(alpha: 0.25)),
      ),
      title: Row(
        children: [
          InkWell(
            onTap: () => _scaffoldKey.currentState?.openDrawer(),
            borderRadius: TokensRadio.sm,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: TokensRadio.sm,
              ),
              child: Icon(
                Icons.menu_rounded,
                color: scheme.primary,
                size: TokensIcono.md,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _ChipEstadoAppBar(
            label: _isOnline ? 'Online' : 'Offline',
            icon: Icons.circle,
            iconSize: 8,
            bgColor: _isOnline ? onlineBg : offlineBg,
            fgColor: _isOnline ? onlineFg : offlineFg,
          ),
          const SizedBox(width: 6),
          _ChipEstadoAppBar(
            label: '80mm',
            icon: Icons.print_outlined,
            iconSize: 13,
            bgColor: _isPrinterReady
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest,
            fgColor: _isPrinterReady ? scheme.primary : scheme.onSurfaceVariant,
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
        border: Border.all(color: fgColor.withValues(alpha: 0.2)),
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
    final scheme = Theme.of(context).colorScheme;
    final isPos = location.startsWith('/pos');
    final isHome = location == '/';
    final isInv = location.startsWith('/inventario');
    final isPed = location.startsWith('/pedidos');
    final isMore = !isPos && !isHome && !isInv && !isPed;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          top: BorderSide(color: scheme.outline.withValues(alpha: 0.25)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              _ItemNavInferior(
                label: 'Caja',
                icon: Icons.point_of_sale_outlined,
                activeIcon: Icons.point_of_sale,
                isActive: isPos,
                onTap: () => context.go('/pos'),
              ),
              _ItemNavInferior(
                label: 'Inicio',
                icon: Icons.home_outlined,
                activeIcon: Icons.home,
                isActive: isHome,
                onTap: () => context.go('/'),
              ),
              _ItemNavInferior(
                label: 'Inventario',
                icon: Icons.inventory_2_outlined,
                activeIcon: Icons.inventory_2,
                isActive: isInv,
                onTap: () => context.go('/inventario'),
              ),
              _ItemNavInferior(
                label: 'Pedidos',
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long,
                isActive: isPed,
                onTap: () => context.go('/pedidos'),
              ),
              _ItemNavInferior(
                label: 'Más',
                icon: Icons.more_horiz_rounded,
                activeIcon: Icons.more_horiz_rounded,
                isActive: isMore,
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
    final scheme = Theme.of(context).colorScheme;
    final fgColor = isActive ? scheme.primary : scheme.onSurfaceVariant;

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
                color: isActive ? scheme.primaryContainer : Colors.transparent,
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
