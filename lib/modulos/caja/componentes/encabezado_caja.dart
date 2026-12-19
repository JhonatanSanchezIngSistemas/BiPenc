import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/indicador_estado_impresora.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import '../../../ui/diseno/tokens.dart';

/// Cabecera compacta de una sola fila para el punto de venta.
class EncabezadoCaja extends StatelessWidget {
  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Indica si el usuario actual es administrador.
  final bool isAdmin;

  /// Callback para abrir el escáner simple desde el menú.
  final VoidCallback onEscaneoSimple;

  /// Callback para activar modo ráfaga.
  final VoidCallback onModoRafaga;

  /// Callback para consulta rápida de precio.
  final VoidCallback onRayito;

  /// Indica si la barra desplegable de búsqueda está visible.
  final bool busquedaAbierta;

  /// Callback opcional para mostrar u ocultar la barra de búsqueda.
  final VoidCallback? onToggleBusqueda;

  /// Constructor estándar.
  const EncabezadoCaja({
    super.key,
    required this.pos,
    required this.isAdmin,
    required this.onEscaneoSimple,
    required this.onModoRafaga,
    required this.onRayito,
    this.busquedaAbierta = false,
    this.onToggleBusqueda,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: TokensEspacio.sm),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(bottom: BorderSide(color: cs.outline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: _buildEstadoClientes(context),
            ),
          ),
          const SizedBox(width: 4),
          if (onToggleBusqueda != null) ...[
            _BotonLupa(activa: busquedaAbierta, onTap: onToggleBusqueda!),
            const SizedBox(width: 4),
          ],
          _InsigniaIcono(child: IndicadorEstadoImpresora.custom()),
          const SizedBox(width: 2),
          _buildMenuSecundario(cs),
        ],
      ),
    );
  }

  Widget _buildEstadoClientes(BuildContext context) {
    final count = pos.items.length;
    final ocupado = count > 0;
    final idx = pos.activeCartIndex + 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PildoraCliente(
          label: ocupado ? 'C$idx · $count' : 'C$idx',
          ocupado: ocupado,
          onTap: () => _abrirSelectorCarritos(context, pos),
        ),
        const SizedBox(width: 2),
        _BotonAgregarCliente(onTap: () => _crearNuevoCliente(context, pos)),
        if (pos.hasPedidoActivo)
          const Padding(
            padding: EdgeInsets.only(left: 2),
            child: _InsigniaSuave(text: 'Pedido'),
          ),
      ],
    );
  }

  Widget _buildMenuSecundario(ColorScheme cs) {
    return PopupMenuButton<String>(
      tooltip: 'Más acciones',
      color: cs.surface,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      icon: Icon(Icons.more_vert, color: cs.onSurfaceVariant, size: 22),
      onSelected: _manejarAccionMenu,
      itemBuilder: (_) => _buildMenuItems(cs),
    );
  }

  void _manejarAccionMenu(String value) {
    RegistroApp.info('Menú Caja: $value', tag: 'UX_ACCION');
    if (value == 'escanear') onEscaneoSimple();
    if (value == 'rafaga') onModoRafaga();
    if (value == 'consulta') onRayito();
  }

  List<PopupMenuEntry<String>> _buildMenuItems(ColorScheme cs) {
    return [
      _crearMenuItem('escanear', Icons.qr_code_scanner_rounded,
          'Escanear producto', cs.primary, cs),
      _crearMenuItem('rafaga', Icons.bolt, 'Modo ráfaga', cs.primary, cs),
      _crearMenuItem('consulta', Icons.flash_on_outlined, 'Consulta rápida',
          cs.onSurfaceVariant, cs),
    ];
  }

  PopupMenuItem<String> _crearMenuItem(
    String value,
    IconData icon,
    String text,
    Color iconColor,
    ColorScheme cs,
  ) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 8),
          Text(text, style: TextStyle(color: cs.onSurface)),
        ],
      ),
    );
  }

  void _crearNuevoCliente(BuildContext context, ProveedorCaja pos) {
    RegistroApp.info('Botón + Nuevo cliente', tag: 'UX_ACCION');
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
    BuildContext context,
    ProveedorCaja pos,
  ) async {
    RegistroApp.info('Abrir selector carritos', tag: 'UX_ACCION');
    final cs = Theme.of(context).colorScheme;
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
      builder: (ctx) => _buildSheetCarritos(ctx, cs, pos),
    );
    if (selected != null) {
      RegistroApp.info('Cambiar carrito a C${selected + 1}', tag: 'UX_ACCION');
      pos.cambiarCarrito(selected);
    }
  }

  Widget _buildSheetCarritos(
    BuildContext ctx,
    ColorScheme cs,
    ProveedorCaja pos,
  ) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHandle(cs),
            Text(
              'Clientes rápidos',
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 8),
            ...List.generate(
              pos.maxCarritos,
              (i) => _buildTileCarrito(ctx, cs, pos, i),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHandle(ColorScheme cs) {
    return Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cs.outline,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  Widget _buildTileCarrito(
    BuildContext ctx,
    ColorScheme cs,
    ProveedorCaja pos,
    int index,
  ) {
    final isActive = index == pos.activeCartIndex;
    final count = pos.cartItemCount(index);
    final ocupado = count > 0;
    final subtitulo = _subtituloCarrito(pos, isActive, count);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: ocupado
            ? cs.primaryContainer.withValues(alpha: 0.45)
            : cs.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isActive
              ? cs.primary
              : (ocupado ? cs.primary.withValues(alpha: 0.35) : cs.outline),
        ),
      ),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: _InsigniaCarrito(label: 'C${index + 1}', ocupado: ocupado),
        title: Text(
          'Cliente ${index + 1}',
          style: TextStyle(
            color: ocupado ? cs.primary : cs.onSurface,
            fontWeight: ocupado ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        subtitle: Text(
          subtitulo,
          style: TextStyle(
            color: ocupado ? cs.onSurface : cs.onSurfaceVariant,
            fontSize: 11.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        trailing: _buildTrailingCarrito(isActive, ocupado),
        onTap: () => Navigator.pop(ctx, index),
      ),
    );
  }

  String _subtituloCarrito(ProveedorCaja pos, bool isActive, int count) {
    if (count == 0) return 'Sin productos';
    final itemsLabel = '$count ${count == 1 ? 'ítem' : 'ítems'}';
    if (!isActive) return itemsLabel;
    return '$itemsLabel · S/. ${pos.totalCobrar.toStringAsFixed(2)}';
  }

  Widget? _buildTrailingCarrito(bool isActive, bool ocupado) {
    if (isActive) {
      return _InsigniaSuave(text: 'Activo', destacada: ocupado);
    }
    if (ocupado) {
      return const _InsigniaSuave(text: 'Ocupado', destacada: true);
    }
    return null;
  }
}

class _PildoraCliente extends StatelessWidget {
  final String label;
  final bool ocupado;
  final VoidCallback onTap;

  const _PildoraCliente({
    required this.label,
    required this.ocupado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bgColor = ocupado ? cs.primary : cs.surfaceContainerHighest;
    final borderColor = ocupado ? cs.primary : cs.outline;
    final textColor = ocupado ? cs.onPrimary : cs.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 36),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _InsigniaCarrito extends StatelessWidget {
  final String label;
  final bool ocupado;

  const _InsigniaCarrito({required this.label, required this.ocupado});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 38,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ocupado ? cs.primary : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ocupado ? cs.primary : cs.outline),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: ocupado ? cs.onPrimary : cs.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          fontSize: 12,
          fontFeatures: const [FontFeature.tabularFigures()],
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
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      padding: EdgeInsets.zero,
      icon: Icon(Icons.add_circle_outline, color: cs.onSurfaceVariant, size: 22),
      tooltip: 'Nuevo cliente (nuevo carrito)',
      onPressed: onTap,
    );
  }
}

class _BotonLupa extends StatelessWidget {
  final bool activa;
  final VoidCallback onTap;

  const _BotonLupa({required this.activa, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: activa ? cs.primaryContainer : cs.surfaceContainerHighest,
        borderRadius: TokensRadio.sm,
        border: Border.all(color: activa ? cs.primary : cs.outline),
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        icon: Icon(
          Icons.search,
          size: 20,
          color: activa ? cs.primary : cs.onSurfaceVariant,
        ),
        tooltip: activa ? 'Cerrar búsqueda' : 'Buscar producto',
        onPressed: onTap,
      ),
    );
  }
}

class _InsigniaSuave extends StatelessWidget {
  final String text;
  final bool destacada;

  const _InsigniaSuave({required this.text, this.destacada = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: destacada ? cs.primary : cs.primaryContainer,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: destacada ? cs.primary : cs.outline),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: destacada ? cs.onPrimary : cs.onPrimaryContainer,
          fontSize: 11,
          fontWeight: destacada ? FontWeight.w600 : FontWeight.w500,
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
