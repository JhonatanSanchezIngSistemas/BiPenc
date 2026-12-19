import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import '../../../ui/diseno/tokens.dart';
import '../../../ui/diseno/componentes_base.dart';

/// Barra inferior de acción rápida para el punto de venta.
class BarraInferiorCaja extends StatelessWidget {
  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Callback para disparar el flujo de cobro.
  final VoidCallback onCobrar;

  /// Muestra el desglose de Subtotal e IGV (ideal para vista de 2 columnas).
  final bool mostrarDesglose;

  /// Constructor estándar.
  const BarraInferiorCaja({
    super.key,
    required this.pos,
    required this.onCobrar,
    this.mostrarDesglose = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TokensEspacio.md,
        TokensEspacio.xs,
        TokensEspacio.md,
        TokensEspacio.md,
      ),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mostrarDesglose) _buildDesglose(cs),
            _buildFilaPrincipal(cs),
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

  Widget _buildDesglose(ColorScheme cs) {
    final style = TextStyle(
      color: cs.onSurfaceVariant,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: TokensEspacio.xs),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: TokensEspacio.sm,
        runSpacing: 2,
        children: [
          Text('Subtotal: S/. ${pos.operacionGravada.toStringAsFixed(2)}',
              style: style),
          Text('IGV: S/. ${pos.igv.toStringAsFixed(2)}', style: style),
        ],
      ),
    );
  }

  Widget _buildFilaPrincipal(ColorScheme cs) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${pos.cantidadArticulos} artículos',
                style: TokensTipografia.cuerpoSecundario.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              Text(
                'S/. ${pos.totalCobrar.toStringAsFixed(2)}',
                style: TokensTipografia.display.copyWith(
                  color: cs.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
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
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(width: TokensEspacio.xs),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: TokensColor.exito,
            foregroundColor: Colors.white,
            disabledBackgroundColor: cs.surfaceContainerHighest,
            disabledForegroundColor: cs.onSurfaceVariant,
            minimumSize: const Size(0, 52),
            padding: const EdgeInsets.symmetric(horizontal: TokensEspacio.md),
            shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          onPressed: pos.items.isEmpty || !pos.cobroHabilitado
              ? null
              : () {
                  RegistroApp.info('Botón COBRAR', tag: 'UX_ACCION');
                  onCobrar();
                },
          icon: const Icon(Icons.point_of_sale_rounded, size: 20),
          label: const Text('COBRAR'),
        ),
      ],
    );
  }
}
