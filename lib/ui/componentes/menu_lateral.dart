import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../servicios/servicio_sesion.dart';
import '../../datos/modelos/perfil.dart';
import '../diseno/tokens.dart';
import '../diseno/componentes_base.dart';

class MenuLateral extends StatelessWidget {
  final bool isPermanent;
  const MenuLateral({super.key, this.isPermanent = false});

  String _obtenerRutaActual(BuildContext context) {
    try {
      return GoRouter.of(context).routeInformationProvider.value.uri.path;
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final sesion = ServicioSesion();
    final perfil = sesion.perfil;
    final isAdmin = sesion.rol == RolesApp.admin;
    final currentPath = _obtenerRutaActual(context);

    final content = Column(
      children: [
        _UserHeader(perfil: perfil, isCompact: isPermanent),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              _DrawerItem(
                icon: Icons.home_outlined,
                label: 'Inicio',
                onTap: () => context.go('/'),
                isActive: currentPath == '/',
              ),
              _DrawerItem(
                icon: Icons.point_of_sale_outlined,
                label: 'Punto de Venta',
                onTap: () => context.go('/pos'),
                isActive: currentPath.startsWith('/pos'),
              ),
              _DrawerItem(
                icon: Icons.list_alt_outlined,
                label: 'Pedidos y Listas',
                onTap: () => context.go('/pedidos'),
                isActive: currentPath.startsWith('/pedidos'),
              ),
              const Divider(color: TokensColor.borde, indent: 20, endIndent: 20),
              _DrawerItem(
                icon: Icons.inventory_2_outlined,
                label: 'Inventario',
                onTap: () => context.go('/inventario'),
                isActive: currentPath.startsWith('/inventario'),
              ),
              _DrawerItem(
                icon: Icons.receipt_long_outlined,
                label: 'Boletas y Reportes',
                onTap: () => context.go('/boletas'),
                isActive: currentPath.startsWith('/boletas'),
              ),
              if (isAdmin) ...[
                const Divider(color: TokensColor.borde, indent: 20, endIndent: 20),
                const Padding(
                  padding: EdgeInsets.only(left: 20, top: 10, bottom: 5),
                  child: Text(
                    'ADMINISTRACIÓN',
                    style: TextStyle(
                      color: TokensColor.textoMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                _DrawerItem(
                  icon: Icons.admin_panel_settings_outlined,
                  label: 'Tablero de Control',
                  onTap: () => context.go('/admin/dashboard'),
                  isActive: currentPath.startsWith('/admin/dashboard'),
                ),
                _DrawerItem(
                  icon: Icons.fact_check_outlined,
                  label: 'Logs y Auditoría',
                  onTap: () => context.go('/admin/logs'),
                  isActive: currentPath.startsWith('/admin/logs'),
                ),
                _DrawerItem(
                  icon: Icons.settings_outlined,
                  label: 'Configuración',
                  onTap: () => context.go('/config_dashboard'),
                  isActive: currentPath.startsWith('/config_dashboard'),
                ),
                _DrawerItem(
                  icon: Icons.business_outlined,
                  label: 'Configuración de Empresa',
                  onTap: () => context.go('/settings/empresa'),
                  isActive: currentPath.startsWith('/settings/empresa'),
                ),
              ],
            ],
          ),
        ),
        const Divider(color: TokensColor.borde, height: 1),
        _DrawerItem(
          icon: Icons.logout_rounded,
          label: 'Cerrar Sesión',
          color: TokensColor.error,
          onTap: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Cerrar Sesión'),
                content: const Text('¿Estás seguro de que deseas salir?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salir', style: TextStyle(color: TokensColor.error))),
                ],
              ),
            );
            if (confirm == true) {
              await sesion.logoutCompleto();
              if (context.mounted) context.go('/login');
            }
          },
        ),
        const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            'BiPenc Diamond Edition v1.0.1+2',
            style: TextStyle(color: TokensColor.textoMuted, fontSize: 10),
          ),
        ),
      ],
    );

    if (isPermanent) {
      return Container(
        width: 250,
        decoration: const BoxDecoration(
          color: TokensColor.fondo,
          border: Border(right: BorderSide(color: TokensColor.borde)),
        ),
        child: content,
      );
    }

    return Drawer(
      backgroundColor: TokensColor.fondo,
      child: content,
    );
  }
}

class _UserHeader extends StatelessWidget {
  final Perfil? perfil;
  final bool isCompact;
  const _UserHeader({required this.perfil, this.isCompact = false});

  @override
  Widget build(BuildContext context) {
    final isAdmin = perfil?.rol == RolesApp.admin;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        TokensEspacio.lg,
        isCompact
            ? TokensEspacio.lg
            : MediaQuery.of(context).padding.top + TokensEspacio.md,
        TokensEspacio.lg,
        TokensEspacio.md,
      ),
      decoration: const BoxDecoration(
        color: TokensColor.superficie,
        border: Border(bottom: BorderSide(color: TokensColor.borde)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: TokensColor.primarioContenedor,
            child: Text(
              perfil?.alias.isNotEmpty == true
                  ? perfil!.alias.substring(0, 1).toUpperCase()
                  : 'U',
              style: TokensTipografia.titulo.copyWith(
                color: TokensColor.primario,
              ),
            ),
          ),
          const SizedBox(height: TokensEspacio.sm),
          Text(
            perfil?.alias ?? 'Usuario',
            style: TokensTipografia.subtitulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: TokensEspacio.xxs),
          InsigniaBiPenc(
            texto: (perfil?.rol ?? 'CAJERO').toUpperCase(),
            color: isAdmin ? TokensColor.advertencia : TokensColor.primario,
          ),
        ],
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
    final activeColor = color ?? TokensColor.primario;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: TokensEspacio.xs,
        vertical: TokensEspacio.xxs,
      ),
      child: ListTile(
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
        dense: true,
        shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
        leading: Icon(
          icon,
          color: isActive ? activeColor : TokensColor.textoSecundario,
          size: TokensIcono.md,
        ),
        title: Text(
          label,
          style: TokensTipografia.cuerpo.copyWith(
            color: isActive ? activeColor : TokensColor.textoPrimario,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        tileColor:
            isActive ? activeColor.withValues(alpha: 0.12) : Colors.transparent,
      ),
    );
  }
}
