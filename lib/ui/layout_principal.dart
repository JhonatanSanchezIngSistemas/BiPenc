import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../servicios/servicio_actualizacion.dart';
import '../servicios/servicio_backend.dart';
import '../servicios/servicio_impresion.dart';
import '../utilidades/registro_app.dart';
import 'comun/adaptabilidad.dart';
import 'componentes/menu_lateral.dart';
import 'diseno/tokens.dart';
import 'modales/dialogo_actualizacion.dart';

/// Contenedor principal de la aplicación con navegación adaptativa:
/// sidebar permanente en Tablet/Laptop (`width >= Adaptabilidad.splitPosMin`)
/// y AppBar compacto + barra inferior de 5 pestañas en Celular.
class LayoutPrincipal extends StatefulWidget {
  final Widget child;

  /// Crea el layout principal envolviendo la ruta activa.
  const LayoutPrincipal({super.key, required this.child});

  @override
  State<LayoutPrincipal> createState() => _LayoutPrincipalState();
}

class _LayoutPrincipalState extends State<LayoutPrincipal> {
  static bool _otaCheckedThisRun = false;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  StreamSubscription<bool>? _btSub;
  bool _isOnline = true;
  bool _isPrinterReady = false;
  DateTime? _ultimoAtras;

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
      RegistroApp.warn(
        'Error leyendo conectividad inicial',
        tag: 'CONECTIVIDAD',
        error: e,
      );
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
      RegistroApp.warn('Error en update checker', tag: 'UPDATE', error: e);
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
    } catch (e) {
      // Fallback conservador: ante formato de versión inválido no bloquea la app.
      RegistroApp.debug(
        'Error comparando versiones ($current vs $min): $e',
        tag: 'OTA',
      );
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
    if (location.startsWith('/boletas')) return 'Comprobantes de pago';
    if (location.startsWith('/mas')) return 'Más opciones';
    if (location.startsWith('/settings/profile')) return 'Mi Perfil';
    if (location.startsWith('/settings') || location.startsWith('/config')) {
      return 'Configuración';
    }
    return 'BiPenc';
  }

  bool _esSubrutaMas(String path) =>
      path.startsWith('/boletas') ||
      path.startsWith('/cierre_caja') ||
      path.startsWith('/admin') ||
      path.startsWith('/config_dashboard') ||
      path.startsWith('/settings') ||
      path.startsWith('/debug/logs');

  void _volverDesdeSubruta(BuildContext context, String path) {
    if (context.canPop()) {
      context.pop();
    } else if (path.startsWith('/debug/logs')) {
      context.go('/settings');
    } else if (path.startsWith('/admin/logs')) {
      context.go('/admin/dashboard');
    } else {
      context.go('/mas');
    }
  }

  void _manejarBotonAtras(BuildContext context, String path) {
    if (_esSubrutaMas(path)) {
      _volverDesdeSubruta(context, path);
      return;
    }
    if (path.startsWith('/inventario/') && !context.canPop()) {
      context.go('/inventario');
      return;
    }
    if (context.canPop()) {
      context.pop();
      return;
    }
    if (path != '/pos') {
      context.go('/pos');
      return;
    }
    final ahora = DateTime.now();
    if (_ultimoAtras != null &&
        ahora.difference(_ultimoAtras!) <= const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _ultimoAtras = ahora;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Presiona atrás nuevamente para salir'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final path = GoRouterState.of(context).uri.path;
    final isWide =
        MediaQuery.sizeOf(context).width >= Adaptabilidad.splitPosMin;

    final content = isWide
        ? _buildWideScaffold(theme, widget.child)
        : _buildMobileScaffold(context, theme, path);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _manejarBotonAtras(context, path);
      },
      child: content,
    );
  }

  Widget _buildWideScaffold(ThemeData theme, Widget child) {
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Row(
          children: [
            const MenuLateral(isPermanent: true),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileScaffold(
    BuildContext context,
    ThemeData theme,
    String path,
  ) {
    final isPos = path.startsWith('/pos');
    final body = isPos
        ? SafeArea(top: true, bottom: false, child: widget.child)
        : widget.child;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: isPos ? null : _buildMobileAppBar(context, path),
      body: body,
      bottomNavigationBar: _BarraNavegacionInferior(location: path),
    );
  }

  PreferredSizeWidget _buildMobileAppBar(BuildContext context, String path) {
    final scheme = Theme.of(context).colorScheme;
    final showBack = _esSubrutaMas(path);
    final title = _resolveTitle(path);

    return AppBar(
      toolbarHeight: 46,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: scheme.surface,
      automaticallyImplyLeading: false,
      leadingWidth: showBack ? 44 : null,
      leading: showBack ? _buildBotonAtras(context) : null,
      titleSpacing: showBack ? 0 : 12,
      shape: Border(
        bottom: BorderSide(color: scheme.outline.withValues(alpha: 0.25)),
      ),
      title: _buildTituloConEstado(context, title),
    );
  }

  Widget _buildBotonAtras(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    return IconButton(
      icon: const Icon(Icons.arrow_back_rounded, size: 20),
      tooltip: 'Volver',
      onPressed: () => _volverDesdeSubruta(context, path),
    );
  }

  Widget _buildTituloConEstado(BuildContext context, String title) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(width: 8),
        ..._buildChipsEstado(context),
      ],
    );
  }

  List<Widget> _buildChipsEstado(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final onlineBg =
        isDark ? TokensColor.exito.withValues(alpha: 0.18) : TokensColor.exitoContenedor;
    final onlineFg =
        isDark ? TokensColor.exitoOscuro : TokensColor.exitoTexto;

    return [
      _ChipEstadoAppBar(
        label: _isOnline ? 'Online' : 'Offline',
        icon: Icons.circle,
        iconSize: 8,
        bgColor: _isOnline ? onlineBg : scheme.errorContainer,
        fgColor: _isOnline ? onlineFg : scheme.error,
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
    ];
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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

  const _BarraNavegacionInferior({required this.location});

  void _irA(BuildContext context, String ruta) {
    RegistroApp.info('Tab inferior: $ruta', tag: 'UX_ACCION');
    context.go(ruta);
  }

  bool _esRutaMas(String path) =>
      path.startsWith('/mas') ||
      path.startsWith('/boletas') ||
      path.startsWith('/cierre_caja') ||
      path.startsWith('/admin') ||
      path.startsWith('/config_dashboard') ||
      path.startsWith('/settings');

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPos = location.startsWith('/pos');
    final isHome = location == '/';
    final isInv = location.startsWith('/inventario');
    final isPed = location.startsWith('/pedidos');
    final isMore = _esRutaMas(location);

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
                label: 'Inicio',
                icon: Icons.home_outlined,
                activeIcon: Icons.home,
                isActive: isHome,
                onTap: () => _irA(context, '/'),
              ),
              _ItemNavInferior(
                label: 'Caja',
                icon: Icons.point_of_sale_outlined,
                activeIcon: Icons.point_of_sale,
                isActive: isPos,
                onTap: () => _irA(context, '/pos'),
              ),
              _ItemNavInferior(
                label: 'Inventario',
                icon: Icons.inventory_2_outlined,
                activeIcon: Icons.inventory_2,
                isActive: isInv,
                onTap: () => _irA(context, '/inventario'),
              ),
              _ItemNavInferior(
                label: 'Pedidos',
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long,
                isActive: isPed,
                onTap: () => _irA(context, '/pedidos'),
              ),
              _ItemNavInferior(
                label: 'Más',
                icon: Icons.more_horiz_rounded,
                activeIcon: Icons.more_horiz_rounded,
                isActive: isMore,
                onTap: () => _irA(context, '/mas'),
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
