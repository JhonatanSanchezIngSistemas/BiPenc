import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../ui/diseno/tokens.dart';

/// Cuadrícula 2×2 de acciones rápidas operativas para `PantallaInicio`.
class GridAccionesInicio extends StatelessWidget {
  const GridAccionesInicio({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Acciones rápidas',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: TokensColor.primario,
              ),
            ),
            Text(
              'OPERACIONES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: TokensColor.textoSecundario,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TarjetaAccion(
                titulo: 'Nueva Venta',
                subtitulo: 'Abrir caja',
                icono: Icons.point_of_sale_rounded,
                bgIcono: TokensColor.primarioContenedor,
                colorIcono: TokensColor.primario,
                onTap: () => context.go('/pos'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TarjetaAccion(
                titulo: 'Inventario',
                subtitulo: 'Buscar productos',
                icono: Icons.inventory_2_outlined,
                bgIcono: TokensColor.primarioContenedor,
                colorIcono: TokensColor.primario,
                onTap: () => context.go('/inventario'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TarjetaAccion(
                titulo: 'Pedidos',
                subtitulo: 'Ver pendientes',
                icono: Icons.receipt_long_outlined,
                bgIcono: TokensColor.primarioContenedor,
                colorIcono: TokensColor.primario,
                onTap: () => context.go('/pedidos'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TarjetaAccion(
                titulo: 'Cierre de Caja',
                subtitulo: 'Conciliar pagos',
                icono: Icons.lock_clock_outlined,
                bgIcono: TokensColor.doradoContenedor,
                colorIcono: TokensColor.doradoTexto,
                onTap: () => context.go('/cierre_caja'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TarjetaAccion extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final IconData icono;
  final Color bgIcono;
  final Color colorIcono;
  final VoidCallback onTap;

  const _TarjetaAccion({
    required this.titulo,
    required this.subtitulo,
    required this.icono,
    required this.bgIcono,
    required this.colorIcono,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: TokensRadio.lg,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: TokensColor.superficie,
          borderRadius: TokensRadio.lg,
          border: Border.all(color: TokensColor.borde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: bgIcono,
                borderRadius: TokensRadio.sm,
              ),
              child: Icon(icono, size: 20, color: colorIcono),
            ),
            const SizedBox(height: 10),
            Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: TokensColor.textoPrimario,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: TokensColor.textoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta compacta de estado de conexiones operativas (Sync, Impresora, Yape).
class TarjetaConexionesInicio extends StatelessWidget {
  final bool isOnline;
  final int pendientesSync;
  final bool printerConnected;
  final bool yapeActivo;

  const TarjetaConexionesInicio({
    super.key,
    required this.isOnline,
    required this.pendientesSync,
    required this.printerConnected,
    required this.yapeActivo,
  });

  @override
  Widget build(BuildContext context) {
    final syncLabel = !isOnline
        ? 'Offline'
        : (pendientesSync > 0 ? '$pendientesSync pend.' : 'Sync OK');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TokensColor.superficie,
        borderRadius: TokensRadio.lg,
        border: Border.all(color: TokensColor.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Conexiones',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: TokensColor.primario,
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
    final Color color = advertencia
        ? TokensColor.advertencia
        : (activo ? TokensColor.exito : TokensColor.textoMuted);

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
                  ? TokensColor.textoPrimario
                  : TokensColor.textoSecundario,
            ),
          ),
        ),
      ],
    );
  }
}
