import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/ui/indicador_estado_impresora.dart';
import '../../../ui/diseno/tokens.dart';

/// Cabecera compacta de una sola fila para el punto de venta.
class EncabezadoCaja extends StatelessWidget {
  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Indica si el usuario actual es administrador.
  final bool isAdmin;

  /// Indica si el modo de escaneo continuo (ráfaga) está activo.
  final bool modoEscaneoContinuo;

  /// Callback para escaneo simple.
  final VoidCallback onEscaneoSimple;

  /// Callback para activar modo ráfaga.
  final VoidCallback onModoRafaga;

  /// Callback para consulta rápida de precio.
  final VoidCallback onRayito;

  /// Callback para agregar producto nuevo o manual.
  final VoidCallback onAgregarProducto;

  /// Callback para agregar producto genérico/manual.
  final VoidCallback onAgregarGenerico;

  /// Constructor estándar.
  const EncabezadoCaja({
    super.key,
    required this.pos,
    required this.isAdmin,
    required this.modoEscaneoContinuo,
    required this.onEscaneoSimple,
    required this.onModoRafaga,
    required this.onRayito,
    required this.onAgregarProducto,
    required this.onAgregarGenerico,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TokensEspacio.sm,
        vertical: TokensEspacio.xxs,
      ),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(bottom: BorderSide(color: cs.outline)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: _buildEstadoClientes(context, cs)),
              const SizedBox(width: 8),
              _InsigniaIcono(child: IndicadorEstadoImpresora.custom()),
              const SizedBox(width: 4),
              _buildMenuSecundario(cs),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _BotonAccionRapida(
                  icon: Icons.qr_code_scanner_rounded,
                  label: 'Escanear',
                  onTap: onEscaneoSimple,
                  active: modoEscaneoContinuo,
                  tooltip: 'Escanear producto',
                  isAdmin: isAdmin,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _BotonAccionRapida(
                  icon: Icons.add_box_outlined,
                  label: '+ Producto',
                  onTap: onAgregarProducto,
                  tooltip: 'Crear o agregar producto',
                  isAdmin: isAdmin,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEstadoClientes(BuildContext context, ColorScheme cs) {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          _PildoraCliente(
            label: 'C${pos.activeCartIndex + 1}',
            isAdmin: isAdmin,
            onTap: () => _abrirSelectorCarritos(context, pos),
          ),
          const SizedBox(width: 6),
          _BotonAgregarCliente(onTap: () => _crearNuevoCliente(context, pos)),
          if (pos.hasPedidoActivo)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: _InsigniaSuave(text: 'Pedido'),
            ),
        ],
      ),
    );
  }

  Widget _buildMenuSecundario(ColorScheme cs) {
    return PopupMenuButton<String>(
      tooltip: 'Más acciones',
      color: cs.surface,
      icon: Icon(Icons.more_vert, color: cs.onSurfaceVariant),
      onSelected: (value) {
        if (value == 'generico') onAgregarGenerico();
        if (value == 'rafaga') onModoRafaga();
        if (value == 'consulta') onRayito();
      },
      itemBuilder: (_) => _buildMenuItems(cs),
    );
  }

  List<PopupMenuEntry<String>> _buildMenuItems(ColorScheme cs) {
    return [
      PopupMenuItem(
        value: 'generico',
        child: Row(
          children: [
            Icon(Icons.edit_note_outlined, size: 18, color: cs.onSurfaceVariant),
            const SizedBox(width: 8),
            Text('Producto rápido (manual)',
                style: TextStyle(color: cs.onSurface)),
          ],
        ),
      ),
      PopupMenuItem(
        value: 'rafaga',
        child: Row(
          children: [
            Icon(Icons.bolt, size: 18, color: cs.primary),
            const SizedBox(width: 8),
            Text('Modo ráfaga', style: TextStyle(color: cs.onSurface)),
          ],
        ),
      ),
      PopupMenuItem(
        value: 'consulta',
        child: Row(
          children: [
            Icon(Icons.flash_on_outlined, size: 18, color: cs.onSurfaceVariant),
            const SizedBox(width: 8),
            Text('Consulta rápida', style: TextStyle(color: cs.onSurface)),
          ],
        ),
      ),
    ];
  }

  void _crearNuevoCliente(BuildContext context, ProveedorCaja pos) {
    final next = List.generate(pos.maxCarritos, (i) => i).firstWhere(
      (i) => i != pos.activeCartIndex && pos.isCartEmpty(i),
      orElse: () => -1,
    );

    if (next == -1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Ya hay 5 clientes abiertos. Usa el menú para cambiar.'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    pos.cambiarCarrito(next);
  }

  Future<void> _abrirSelectorCarritos(
      BuildContext context, ProveedorCaja pos) async {
    final cs = Theme.of(context).colorScheme;
    final bool adminActivo = ServicioSesion().rol == RolesApp.admin;
    final Color activeColor = adminActivo ? TokensColor.advertencia : cs.primary;

    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      builder: (ctx) => _buildSheetCarritos(ctx, cs, pos, activeColor),
    );

    if (selected != null) pos.cambiarCarrito(selected);
  }

  Widget _buildSheetCarritos(
    BuildContext ctx,
    ColorScheme cs,
    ProveedorCaja pos,
    Color activeColor,
  ) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: cs.outline,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Text(
              'Clientes rápidos',
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 6),
            ...List.generate(pos.maxCarritos, (i) {
              final isActive = i == pos.activeCartIndex;
              final count = pos.cartItemCount(i);
              return ListTile(
                dense: true,
                leading: Icon(
                  isActive
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: isActive ? activeColor : cs.onSurfaceVariant,
                ),
                title: Text('C${i + 1}', style: TextStyle(color: cs.onSurface)),
                subtitle: Text(
                  count == 0 ? 'Sin productos' : '$count en carrito',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                ),
                trailing: isActive ? const _InsigniaSuave(text: 'Activo') : null,
                onTap: () => Navigator.pop(ctx, i),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _PildoraCliente extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isAdmin;
  const _PildoraCliente({
    required this.label,
    required this.onTap,
    this.isAdmin = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bgColor = isAdmin ? TokensColor.doradoContenedor : cs.primaryContainer;
    final borderColor =
        isAdmin ? TokensColor.dorado : cs.primary.withValues(alpha: 0.3);
    final textColor = isAdmin ? TokensColor.doradoTexto : cs.onPrimaryContainer;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(color: textColor, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _BotonAgregarCliente extends StatelessWidget {
  final VoidCallback onTap;
  const _BotonAgregarCliente({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IconButton(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      icon: Icon(Icons.add_circle_outline, color: cs.onSurfaceVariant, size: 22),
      tooltip: 'Nuevo cliente (nuevo carrito)',
      onPressed: onTap,
    );
  }
}

class _InsigniaSuave extends StatelessWidget {
  final String text;
  const _InsigniaSuave({required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outline),
      ),
      child: Text(
        text,
        style: TextStyle(color: cs.onPrimaryContainer, fontSize: 11),
      ),
    );
  }
}

class _BotonAccionRapida extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String tooltip;
  final bool active;
  final bool isAdmin;

  const _BotonAccionRapida({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.tooltip,
    this.active = false,
    this.isAdmin = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accentColor = isAdmin ? TokensColor.advertencia : cs.primary;
    final fgColor = active ? accentColor : cs.onSurface;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: active
                ? accentColor.withValues(alpha: 0.15)
                : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? accentColor : cs.outline,
              width: 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: active ? accentColor : cs.onSurfaceVariant, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InsigniaIcono extends StatelessWidget {
  final Widget child;
  const _InsigniaIcono({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: TokensRadio.sm,
        border: Border.all(color: cs.outline),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}
