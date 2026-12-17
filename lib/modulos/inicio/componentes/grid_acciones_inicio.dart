import 'package:flutter/material.dart';
import '../../../ui/diseno/tokens.dart';

/// Tarjeta compacta de estado de conexiones operativas (Sync, Impresora, Yape).
class TarjetaConexionesInicio extends StatelessWidget {
  final bool isOnline;
  final int pendientesSync;
  final bool printerConnected;
  final bool yapeActivo;

  /// Crea una tarjeta con el estado actual de sincronización, impresora y Yape.
  const TarjetaConexionesInicio({
    super.key,
    required this.isOnline,
    required this.pendientesSync,
    required this.printerConnected,
    required this.yapeActivo,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final syncLabel = !isOnline
        ? 'Offline'
        : (pendientesSync > 0 ? '$pendientesSync pend.' : 'Sync OK');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: TokensRadio.lg,
        border: Border.all(color: scheme.outline.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Conexiones',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _EstadoConexionItem(
                  icono: Icons.sync_rounded,
                  texto: syncLabel,
                  activo: isOnline && pendientesSync == 0,
                  advertencia: isOnline && pendientesSync > 0,
                ),
              ),
              Expanded(
                child: _EstadoConexionItem(
                  icono: Icons.print_outlined,
                  texto: printerConnected ? '80mm lista' : 'Sin impresora',
                  activo: printerConnected,
                ),
              ),
              Expanded(
                child: _EstadoConexionItem(
                  icono: Icons.qr_code_2_rounded,
                  texto: yapeActivo ? 'Yape activo' : 'Yape inactivo',
                  activo: yapeActivo,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EstadoConexionItem extends StatelessWidget {
  final IconData icono;
  final String texto;
  final bool activo;
  final bool advertencia;

  const _EstadoConexionItem({
    required this.icono,
    required this.texto,
    required this.activo,
    this.advertencia = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color color = advertencia
        ? TokensColor.advertencia
        : (activo ? TokensColor.exito : scheme.onSurfaceVariant);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 15, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: activo || advertencia
                  ? scheme.onSurface
                  : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
