import 'package:flutter/material.dart';
import '../../../ui/diseno/tokens.dart';

/// Tarjeta corporativa Navy con el resumen de ventas del día seleccionado
/// y un mini gráfico de 7 barras verticales.
class TarjetaVentasDia extends StatelessWidget {
  final double totalDia;
  final int cantidadVentas;
  final List<double> barras7Dias;
  final bool cargando;
  final VoidCallback onRefresh;

  const TarjetaVentasDia({
    super.key,
    required this.totalDia,
    required this.cantidadVentas,
    required this.barras7Dias,
    required this.cargando,
    required this.onRefresh,
  });

  String _formatearMonto(double valor) {
    final fixed = valor.toStringAsFixed(2);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (int i = 0; i < intPart.length; i++) {
      final revIdx = intPart.length - i;
      if (i > 0 && revIdx % 3 == 0 && intPart[i - 1] != '-') {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    return 'S/ ${buf.toString()}.${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final conteoTexto = cantidadVentas == 1
        ? '1 venta registrada'
        : '$cantidadVentas ventas registradas';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TokensColor.primario,
        borderRadius: TokensRadio.lg,
        border: isDark
            ? Border.all(color: scheme.outline.withValues(alpha: 0.25))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'VENTAS DEL DÍA',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: TokensColor.textoSobreNavy,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: cargando ? null : onRefresh,
                borderRadius: TokensRadio.pildora,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: const BoxDecoration(
                    color: TokensColor.barraInactivaNavy,
                    borderRadius: TokensRadio.pildora,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.refresh_rounded,
                        size: 13,
                        color: cargando
                            ? TokensColor.dorado
                            : TokensColor.textoSobreNavy,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Actualizar',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: TokensColor.textoSobreNavy,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  _formatearMonto(totalDia),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.6,
                    height: 1.1,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _MiniGraficoBarras(valores: barras7Dias),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            conteoTexto,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: TokensColor.textoSobreNavy,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniGraficoBarras extends StatelessWidget {
  final List<double> valores;

  const _MiniGraficoBarras({required this.valores});

  @override
  Widget build(BuildContext context) {
    final datos = valores.length == 7 ? valores : List<double>.filled(7, 0);
    final maxVal = datos.fold<double>(0, (m, v) => v > m ? v : m);

    return SizedBox(
      height: 36,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (int i = 0; i < 7; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            _BarraDia(
              ratio: maxVal > 0 ? (datos[i] / maxVal).clamp(0.15, 1.0) : 0.2,
              isLast: i == 6,
            ),
          ],
        ],
      ),
    );
  }
}

class _BarraDia extends StatelessWidget {
  final double ratio;
  final bool isLast;

  const _BarraDia({required this.ratio, required this.isLast});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 36 * ratio,
      decoration: BoxDecoration(
        color: isLast ? TokensColor.dorado : TokensColor.barraInactivaNavy,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}
