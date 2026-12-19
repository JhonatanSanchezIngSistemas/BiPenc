import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/modulos/pedidos/componentes/widgets_detalle_pedido.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Sección informativa con montos, contacto y datos de entrega del pedido.
class SeccionInfoPedido extends StatelessWidget {
  /// Pedido cuyos datos financieros y logísticos se renderizan.
  final Pedido orden;

  /// Crea la sección informativa para [orden].
  const SeccionInfoPedido({
    super.key,
    required this.orden,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FilaMontoPedido(
          icon: Icons.attach_money,
          label: 'Pagado / Total',
          value:
              'S/.${orden.montoAdelantado.toStringAsFixed(2)} / S/.${orden.totalLista.toStringAsFixed(2)}',
        ),
        const SizedBox(height: 12),
        _FilaMontoPedido(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Saldo Pendiente',
          value: 'S/.${orden.saldoPendiente.toStringAsFixed(2)}',
        ),
        const SizedBox(height: 12),
        FilaInfo(
          icon: Icons.phone,
          label: 'Teléfono',
          value: orden.telefonoContacto?.isNotEmpty == true
              ? orden.telefonoContacto!
              : 'No registrado',
        ),
        const SizedBox(height: 12),
        FilaInfo(
          icon: Icons.badge_outlined,
          label: 'Responsables',
          value: orden.responsable?.isNotEmpty == true
              ? orden.responsable!
              : 'Sin asignar',
        ),
        const SizedBox(height: 12),
        FilaInfo(
          icon: Icons.inventory_2_outlined,
          label: 'Bultos',
          value: orden.bultos > 0 ? '${orden.bultos}' : 'No indicado',
        ),
        const SizedBox(height: 12),
        FilaInfo(
          icon: Icons.child_friendly,
          label: 'Destinatario',
          value: orden.meta.destinatario ?? 'No indicado',
        ),
        const SizedBox(height: 12),
        FilaInfo(
          icon: Icons.calendar_today,
          label: 'Fecha de Recojo',
          value: DateFormat('dd/MM/yyyy HH:mm').format(orden.fechaRecojo),
        ),
      ],
    );
  }
}

/// Fila informativa adaptable a tema claro/oscuro con cifras tabulares para montos.
class _FilaMontoPedido extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _FilaMontoPedido({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: scheme.primary),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 14,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
