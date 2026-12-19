import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../datos/modelos/perfil.dart';
import '../../servicios/servicio_sesion.dart';
import '../../utilidades/registro_app.dart';
import '../diseno/componentes_base.dart';
import '../diseno/tokens.dart';

/// Menú lateral único de navegación de BiPenc.
///
/// En modo permanente (`isPermanent: true`, Tablet/Laptop `width >= 800`)
/// muestra todas las vistas operativas en orden y una tarjeta de usuario en
/// el pie que navega a `/settings/profile`.
/// En modo Drawer (`isPermanent: false`, Celular `width < 800`) muestra
/// únicamente las rutas secundarias que no están en la barra inferior.
class MenuLateral extends StatelessWidget {
  final bool isPermanent;

  /// Crea el menú lateral permanente o de cajón móvil.
  const MenuLateral({super.key, this.isPermanent = false});

  String _obtenerRutaActual(BuildContext context) {
    try {
      return GoRouterState.of(context).uri.path;
    } catch (e) {
      RegistroApp.debug(
        'GoRouterState no disponible, usando provider: $e',
        tag: 'NAV',
      );
      try {
        return GoRouter.of(context).routeInformationProvider.value.uri.path;
      } catch (e2) {
        RegistroApp.debug(
          'GoRouter no disponible en MenuLateral: $e2',
          tag: 'NAV',
        );
        return '';
      }
    }
  }

  void _navegar(BuildContext context, String ruta) {
    if (!isPermanent && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    context.go(ruta);
  }

  Future<void> _confirmarCerrarSesion(
    BuildContext context,
    ServicioSesion sesion,
  ) async {
    final scheme = Theme.of(context).colorScheme;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar Sesión'),
        content: const Text('¿Estás seguro de que deseas salir?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Salir', style: TextStyle(color: scheme.error)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await sesion.logoutCompleto();
      if (context.mounted) context.go('/login');
    }
  }

  List<Widget> _buildMenuItems(
    BuildContext context,
    String currentPath,
    bool isAdmin,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final dividerColor = scheme.outline.withValues(alpha: 0.25);

    return [
      if (isPermanent) ...[
        _DrawerItem(
          icon: Icons.point_of_sale_outlined,
          label: 'Caja (POS)',
          isActive: currentPath.startsWith('/pos'),
          onTap: () => _navegar(context, '/pos'),
        ),
        _DrawerItem(
          icon: Icons.home_outlined,
          label: 'Inicio',
          isActive: currentPath == '/',
          onTap: () => _navegar(context, '/'),
        ),
        _DrawerItem(
          icon: Icons.inventory_2_outlined,
          label: 'Inventario',
          isActive: currentPath.startsWith('/inventario'),
          onTap: () => _navegar(context, '/inventario'),
        ),
        _DrawerItem(
          icon: Icons.receipt_long_outlined,
          label: 'Pedidos',
          isActive: currentPath.startsWith('/pedidos'),
          onTap: () => _navegar(context, '/pedidos'),
        ),
        Divider(color: dividerColor, indent: 16, endIndent: 16),
      ],
      _DrawerItem(
        icon: Icons.description_outlined,
        label: 'Comprobantes de pago',
        isActive: currentPath.startsWith('/boletas'),
        onTap: () => _navegar(context, '/boletas'),
      ),
      _DrawerItem(
        icon: Icons.lock_clock_outlined,
        label: 'Cierre de Caja',
        isActive: currentPath.startsWith('/cierre_caja'),
        onTap: () => _navegar(context, '/cierre_caja'),
      ),
      if (isAdmin) ...[
        Divider(color: dividerColor, indent: 16, endIndent: 16),
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 8, bottom: 4),
          child: Text(
            'ADMINISTRACIÓN',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ),
        _DrawerItem(
          icon: Icons.admin_panel_settings_outlined,
          label: 'Tablero Admin',
          isActive: currentPath.startsWith('/admin/dashboard'),
          onTap: () => _navegar(context, '/admin/dashboard'),
        ),
        _DrawerItem(
          icon: Icons.settings_outlined,
          label: 'Configuración',
          isActive: currentPath.startsWith('/config_dashboard'),
          onTap: () => _navegar(context, '/config_dashboard'),
        ),
      ],
      if (!isPermanent) ...[
        Divider(color: dividerColor, indent: 16, endIndent: 16),
        _DrawerItem(
          icon: Icons.person_outline_rounded,
          label: 'Mi Perfil',
          isActive: currentPath.startsWith('/settings/profile'),
          onTap: () => _navegar(context, '/settings/profile'),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sesion = ServicioSesion();
    final perfil = sesion.perfil;
    final isAdmin = sesion.rol == RolesApp.admin;
    final currentPath = _obtenerRutaActual(context);
    final dividerColor = scheme.outline.withValues(alpha: 0.25);

    final content = Column(
      children: [
        _SidebarBrandHeader(isPermanent: isPermanent),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: TokensEspacio.xs),
            children: _buildMenuItems(context, currentPath, isAdmin),
          ),
        ),
        Divider(color: dividerColor, height: 1),
        if (isPermanent)
          _UserFooterCard(
            perfil: perfil,
            isActive: currentPath.startsWith('/settings/profile'),
            onTap: () => _navegar(context, '/settings/profile'),
          ),
        _DrawerItem(
          icon: Icons.logout_rounded,
          label: 'Cerrar Sesión',
          color: scheme.error,
          onTap: () => _confirmarCerrarSesion(context, sesion),
        ),
        const SizedBox(height: TokensEspacio.xs),
      ],
    );

    if (isPermanent) {
      return Container(
        width: 240,
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(right: BorderSide(color: dividerColor)),
        ),
        child: SafeArea(child: content),
      );
    }

    return Drawer(
      backgroundColor: scheme.surface,
      child: SafeArea(child: content),
    );
  }
}

class _SidebarBrandHeader extends StatelessWidget {
  final bool isPermanent;

  const _SidebarBrandHeader({required this.isPermanent});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        TokensEspacio.md,
        isPermanent ? TokensEspacio.md : TokensEspacio.sm,
        TokensEspacio.md,
        TokensEspacio.md,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          bottom: BorderSide(color: scheme.outline.withValues(alpha: 0.25)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: TokensRadio.sm,
            ),
            child: Icon(
              Icons.storefront_rounded,
              color: scheme.onPrimary,
              size: 18,
            ),
          ),
          const SizedBox(width: TokensEspacio.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BiPenc',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                    height: 1.1,
                  ),
                ),
                Text(
                  'OmniRetail Suite',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserFooterCard extends StatelessWidget {
  final Perfil? perfil;
  final bool isActive;
  final VoidCallback onTap;

  const _UserFooterCard({
    required this.perfil,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final alias = (perfil?.alias ?? '').trim().isNotEmpty
        ? perfil!.alias
        : 'Usuario';
    final rol = (perfil?.rol ?? RolesApp.ventas).toUpperCase();
    final isAdmin = perfil?.rol == RolesApp.admin;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TokensEspacio.xs,
        TokensEspacio.xs,
        TokensEspacio.xs,
        0,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: TokensRadio.sm,
        child: Container(
          padding: const EdgeInsets.all(TokensEspacio.sm),
          decoration: BoxDecoration(
            color: isActive
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
            borderRadius: TokensRadio.sm,
            border: Border.all(
              color: isActive
                  ? scheme.primary.withValues(alpha: 0.4)
                  : scheme.outline.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: scheme.primaryContainer,
                child: Text(
                  alias.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: TokensEspacio.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alias,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    InsigniaBiPenc(
                      texto: rol,
                      color: isAdmin ? TokensColor.advertencia : scheme.primary,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final Color? color;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeColor = color ?? scheme.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: TokensEspacio.xs,
        vertical: 2,
      ),
      child: ListTile(
        onTap: onTap,
        dense: true,
        shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
        leading: Icon(
          icon,
          color: color ?? (isActive ? activeColor : scheme.onSurfaceVariant),
          size: TokensIcono.md,
        ),
        title: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: color ?? (isActive ? activeColor : scheme.onSurface),
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        tileColor:
            isActive ? activeColor.withValues(alpha: 0.12) : Colors.transparent,
      ),
    );
  }
}
