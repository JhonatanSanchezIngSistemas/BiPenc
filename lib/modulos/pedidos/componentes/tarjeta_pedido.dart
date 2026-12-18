import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

class TarjetaPedido extends StatelessWidget {
  final Pedido orden;
  final VoidCallback onTap;

  const TarjetaPedido({
    super.key,
    required this.orden,
    required this.onTap,
  });

  Widget _buildBadgeCodigo(BuildContext context, Pedido orden) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: orden.esWeb
                ? (isDark
                    ? TokensColor.info.withValues(alpha: 0.18)
                    : TokensColor.infoContenedor)
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: orden.esWeb
                  ? TokensColor.info.withValues(alpha: 0.35)
                  : scheme.outline,
            ),
          ),
          child: Text(
            orden.codigoDisplay,
            style: TextStyle(
              color: orden.esWeb
                  ? (isDark ? const Color(0xFF93C5FD) : TokensColor.info)
                  : scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ),
        if (orden.esWeb) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'WEB',
              style: TextStyle(
                color: scheme.onPrimaryContainer,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAvisoExpiracion(BuildContext context, Pedido orden) {
    if (!orden.esWeb || orden.expiraAt == null || orden.estado != 'PENDIENTE') {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final expiro = orden.estaExpirado;
    final restante = orden.tiempoRestante;
    final mins = restante != null ? restante.inMinutes : 0;
    final texto = expiro
        ? 'EXPIRADO (> 2 hrs)'
        : (mins > 60
            ? 'Reserva: ${(mins / 60).floor()}h ${mins % 60}m'
            : 'Reserva: ${mins}m restantes');
    final fg = expiro
        ? scheme.onErrorContainer
        : (isDark ? const Color(0xFFFCD34D) : TokensColor.advertenciaTexto);

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: expiro
            ? scheme.errorContainer
            : (isDark
                ? TokensColor.advertencia.withValues(alpha: 0.18)
                : TokensColor.advertenciaContenedor),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: expiro ? scheme.error : TokensColor.advertencia,
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            expiro ? Icons.timer_off_outlined : Icons.timer_outlined,
            size: 14,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            texto,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fechaFormato = DateFormat('dd/MM/yyyy HH:mm').format(orden.llegadaAt);
    final recojoFormato =
        DateFormat('dd/MM/yyyy HH:mm').format(orden.fechaRecojo);
    final estadoColor =
        orden.estaCancelado ? TokensColor.exito : TokensColor.advertencia;
    final estadoLabel = orden.estaCancelado
        ? 'CANCELADO'
        : 'DEBE S/.${orden.saldoPendiente.toStringAsFixed(2)}';

    return Card(
      color: scheme.surface,
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outline),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBadgeCodigo(context, orden),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          orden.clienteNombre,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        if (orden.telefonoContacto != null &&
                            orden.telefonoContacto!.isNotEmpty)
                          Text('Tel: ${orden.telefonoContacto}',
                              style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12)),
                        if (orden.responsable != null &&
                            orden.responsable!.isNotEmpty)
                          Text('Resp: ${orden.responsable}',
                              style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12)),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: estadoColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      estadoLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.attach_money, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pagado: S/.${orden.montoAdelantado.toStringAsFixed(2)} / '
                      'Total: S/.${orden.totalLista.toStringAsFixed(2)}',
                      style: TextStyle(
                          color: scheme.onSurfaceVariant, fontSize: 14),
                    ),
                  ),
                  Icon(Icons.calendar_today, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Llegó: $fechaFormato',
                    style: TextStyle(
                        color: scheme.onSurfaceVariant, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Recojo: $recojoFormato',
                  style: TextStyle(color: scheme.primary, fontSize: 12)),
              _buildAvisoExpiracion(context, orden),
              if (orden.fotosUrls.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.image, size: 16, color: scheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      '${orden.fotosUrls.length} foto${orden.fotosUrls.length > 1 ? 's' : ''}',
                      style: TextStyle(color: scheme.primary, fontSize: 13),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
