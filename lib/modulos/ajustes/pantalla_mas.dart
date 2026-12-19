import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../servicios/servicio_sesion.dart';
import '../../utilidades/registro_app.dart';

/// Pantalla limpia de opciones secundarias (`/mas`) para navegación móvil.
/// Agrupa los módulos administrativos, reportes y perfil fuera de la barra inferior.
class PantallaMas extends StatelessWidget {
  /// Crea la pantalla de Más opciones.
  const PantallaMas({super.key});

  void _navegar(BuildContext context, String ruta) {
    RegistroApp.info('Navegación desde Más -> $ruta', tag: 'UX_ACCION');
    context.go(ruta);
  }

  Future<void> _confirmarLogout(
    BuildContext context,
    ServicioSesion sesion,
  ) async {
    RegistroApp.info(
      'Navegación desde Más -> Cerrar Sesión',
      tag: 'UX_ACCION',
    );
    final confirmar = await _mostrarDialogoLogout(context);
    if (confirmar == true) {
      await sesion.logoutCompleto();
      if (context.mounted) context.go('/login');
    }
  }

  Future<bool?> _mostrarDialogoLogout(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;
    return showDialog<bool>(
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
            child: Text('Salir', style: TextStyle(color: errorColor)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sesion = ServicioSesion();
    final isAdmin = sesion.rol == RolesApp.admin;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _CabeceraUsuarioMas(sesion: sesion, isAdmin: isAdmin),
          const SizedBox(height: 16),
          ..._construirOpciones(context, sesion, isAdmin),
        ],
      ),
    );
  }

  List<Widget> _construirOpciones(
    BuildContext context,
    ServicioSesion sesion,
    bool isAdmin,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return [
      _TarjetaOpcionMas(
        icono: Icons.receipt_long_outlined,
        titulo: 'Boletas y Bajas SUNAT',
        onTap: () => _navegar(context, '/boletas'),
      ),
      _TarjetaOpcionMas(
        icono: Icons.account_balance_wallet_outlined,
        titulo: 'Cierre de Caja',
        onTap: () => _navegar(context, '/cierre_caja'),
      ),
      if (isAdmin) ...[
        _TarjetaOpcionMas(
          icono: Icons.dashboard_outlined,
          titulo: 'Tablero Admin',
          onTap: () => _navegar(context, '/admin/dashboard'),
        ),
        _TarjetaOpcionMas(
          icono: Icons.tune_rounded,
          titulo: 'Configuración',
          onTap: () => _navegar(context, '/config_dashboard'),
        ),
      ],
      _TarjetaOpcionMas(
        icono: Icons.person_outline_rounded,
        titulo: 'Mi Perfil (Datos y Claro/Oscuro)',
        onTap: () => _navegar(context, '/settings/profile'),
      ),
      const SizedBox(height: 8),
      _TarjetaOpcionMas(
        icono: Icons.logout_rounded,
        titulo: 'Cerrar Sesión',
        colorAcento: scheme.error,
        onTap: () => _confirmarLogout(context, sesion),
      ),
    ];
  }
}

class _CabeceraUsuarioMas extends StatelessWidget {
  final ServicioSesion sesion;
  final bool isAdmin;

  const _CabeceraUsuarioMas({required this.sesion, required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rawAlias = (sesion.perfil?.alias ?? '').trim();
    final alias = rawAlias.isNotEmpty ? rawAlias : 'Usuario';
    final rol = (sesion.rol.isNotEmpty ? sesion.rol : RolesApp.ventas)
        .toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: scheme.primaryContainer,
            child: Icon(Icons.person, color: scheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alias,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  isAdmin ? '$rol · Acceso completo' : rol,
                  style: TextStyle(
                    fontSize: 12,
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

class _TarjetaOpcionMas extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final Color? colorAcento;
  final VoidCallback onTap;

  const _TarjetaOpcionMas({
    required this.icono,
    required this.titulo,
    this.colorAcento,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = colorAcento ?? scheme.onSurface;
    final iconColor = colorAcento ?? scheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outline.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Icon(icono, color: iconColor, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
