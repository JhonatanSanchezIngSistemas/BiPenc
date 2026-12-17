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

  Widget _buildBadgeCodigo(Pedido orden) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: orden.esWeb
                ? TokensColor.infoContenedor
                : TokensColor.superficieElevada,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: orden.esWeb
                  ? TokensColor.info.withValues(alpha: 0.35)
                  : TokensColor.borde,
            ),
          ),
          child: Text(
            orden.codigoDisplay,
            style: TextStyle(
              color: orden.esWeb
                  ? TokensColor.info
                  : TokensColor.textoSecundario,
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
              color: TokensColor.primarioContenedor,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'WEB',
              style: TextStyle(
                color: TokensColor.primario,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAvisoExpiracion(Pedido orden) {
    if (!orden.esWeb || orden.expiraAt == null || orden.estado != 'PENDIENTE') {
      return const SizedBox.shrink();
    }
    final expiro = orden.estaExpirado;
    final restante = orden.tiempoRestante;
    final mins = restante != null ? restante.inMinutes : 0;
    final texto = expiro
        ? 'EXPIRADO (> 2 hrs)'
        : (mins > 60
            ? 'Reserva: ${(mins / 60).floor()}h ${mins % 60}m'
            : 'Reserva: ${mins}m restantes');

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: expiro
            ? TokensColor.errorContenedor
            : TokensColor.advertenciaContenedor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: expiro ? TokensColor.error : TokensColor.advertencia,
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            expiro ? Icons.timer_off_outlined : Icons.timer_outlined,
            size: 14,
            color: expiro ? TokensColor.errorTexto : TokensColor.advertenciaTexto,
          ),
          const SizedBox(width: 4),
          Text(
            texto,
            style: TextStyle(
              color:
                  expiro ? TokensColor.errorTexto : TokensColor.advertenciaTexto,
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
    final fechaFormato = DateFormat('dd/MM/yyyy HH:mm').format(orden.llegadaAt);
    final recojoFormato =
        DateFormat('dd/MM/yyyy HH:mm').format(orden.fechaRecojo);
    final estadoColor =
        orden.estaCancelado ? TokensColor.exito : TokensColor.advertencia;
    final estadoLabel = orden.estaCancelado
        ? 'CANCELADO'
        : 'DEBE S/.${orden.saldoPendiente.toStringAsFixed(2)}';

    return Card(
      color: TokensColor.superficie,
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: TokensColor.borde),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBadgeCodigo(orden),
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
                          style: const TextStyle(
                            color: TokensColor.textoPrimario,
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
                              style: const TextStyle(
                                  color: TokensColor.textoSecundario,
                                  fontSize: 12)),
                        if (orden.responsable != null &&
                            orden.responsable!.isNotEmpty)
                          Text('Resp: ${orden.responsable}',
                              style: const TextStyle(
                                  color: TokensColor.textoSecundario,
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
                  const Icon(Icons.attach_money,
                      size: 18, color: TokensColor.primario),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pagado: S/.${orden.montoAdelantado.toStringAsFixed(2)} / '
                      'Total: S/.${orden.totalLista.toStringAsFixed(2)}',
                      style: const TextStyle(
                          color: TokensColor.textoSecundario, fontSize: 14),
                    ),
                  ),
                  const Icon(Icons.calendar_today,
                      size: 18, color: TokensColor.primario),
                  const SizedBox(width: 8),
                  Text(
                    'Llegó: $fechaFormato',
                    style: const TextStyle(
                        color: TokensColor.textoSecundario, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Recojo: $recojoFormato',
                  style: const TextStyle(
                      color: TokensColor.primario, fontSize: 12)),
              _buildAvisoExpiracion(orden),
              if (orden.fotosUrls.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.image,
                        size: 16, color: TokensColor.primario),
                    const SizedBox(width: 8),
                    Text(
                      '${orden.fotosUrls.length} foto${orden.fotosUrls.length > 1 ? 's' : ''}',
                      style: const TextStyle(
                          color: TokensColor.primario, fontSize: 13),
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
