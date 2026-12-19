import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

/// Encabezado del modal de detalle de pedido con código, cliente y estado.
class EncabezadoDetallePedido extends StatelessWidget {
  /// Pedido cuyas credenciales y estado se muestran en el encabezado.
  final Pedido orden;

  /// Crea el encabezado para el detalle de [orden].
  const EncabezadoDetallePedido({
    super.key,
    required this.orden,
  });

  /// Retorna el color semántico correspondiente al [estado] del pedido.
  static Color colorEstadoPedido(BuildContext context, String estado) {
    final scheme = Theme.of(context).colorScheme;
    switch (estado) {
      case 'PENDIENTE':
        return TokensColor.advertencia;
      case 'EN_PROCESO':
        return TokensColor.info;
      case 'COMPLETADO':
        return TokensColor.exito;
      case 'CANCELADO':
        return scheme.error;
      default:
        return scheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _construirInsigniaCodigo(context),
                  if (orden.esWeb) ...[
                    const SizedBox(width: 6),
                    _construirInsigniaWeb(scheme),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                orden.clienteNombre,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'ID: ${orden.id}',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11),
              ),
            ],
          ),
        ),
        _construirInsigniaEstado(context),
      ],
    );
  }

  Widget _construirInsigniaCodigo(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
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
        ),
      ),
    );
  }

  Widget _construirInsigniaWeb(ColorScheme scheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'CATÁLOGO WEB',
        style: TextStyle(
          color: scheme.onPrimaryContainer,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _construirInsigniaEstado(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colorEstadoPedido(context, orden.estado),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        orden.estado,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
