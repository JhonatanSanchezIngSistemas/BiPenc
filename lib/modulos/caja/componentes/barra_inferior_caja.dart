import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import '../../../ui/diseno/tokens.dart';
import '../../../ui/diseno/componentes_base.dart';

/// Barra inferior de acción rápida para el punto de venta móvil.
class BarraInferiorCaja extends StatelessWidget {
  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Callback para disparar el flujo de cobro.
  final VoidCallback onCobrar;

  /// Constructor estándar.
  const BarraInferiorCaja({
    super.key,
    required this.pos,
    required this.onCobrar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TokensEspacio.md,
        TokensEspacio.xs,
        TokensEspacio.md,
        TokensEspacio.md,
      ),
      decoration: const BoxDecoration(
        color: TokensColor.superficie,
        border: Border(top: BorderSide(color: TokensColor.borde)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${pos.cantidadArticulos} artículos',
                        style: TokensTipografia.cuerpoSecundario,
                      ),
                      Text(
                        'S/. ${pos.totalCobrar.toStringAsFixed(2)}',
                        style: TokensTipografia.display.copyWith(
                          color: TokensColor.textoPrimario,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pos.items.isNotEmpty)
                  TextButton(
                    onPressed: () => pos.vaciarCarrito(),
                    child: Text(
                      'Limpiar',
                      style: TokensTipografia.cuerpoSecundario.copyWith(
                        color: TokensColor.textoMuted,
                      ),
                    ),
                  ),
                const SizedBox(width: TokensEspacio.xs),
                BotonBiPenc(
                  texto: 'COBRAR',
                  icono: Icons.point_of_sale_rounded,
                  variante: VarianteBoton.exito,
                  onPressed: pos.items.isEmpty || !pos.cobroHabilitado
                      ? null
                      : onCobrar,
                ),
              ],
            ),
            if (!pos.cobroHabilitado) ...[
              const SizedBox(height: TokensEspacio.xs),
              const Center(
                child: InsigniaBiPenc(
                  texto: 'Caja cerrada / modo inventario',
                  icono: Icons.lock_clock_rounded,
                  color: TokensColor.advertencia,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
