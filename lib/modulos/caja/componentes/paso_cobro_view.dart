import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'selector_pago.dart';

/// Vista del Paso 1 (`1/2 · Cobro`) del modal de cobro POS.
class PasoCobroView extends StatelessWidget {
  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Controlador del monto recibido en efectivo.
  final TextEditingController montoCtrl;

  /// Indica si el usuario ya editó o fijó el monto recibido.
  final bool montoEditado;

  /// Indica si el vuelto en efectivo fue confirmado manualmente.
  final bool vueltoConfirmado;

  /// Indica si es válido avanzar al Paso 2 (`2/2 · Comprobante`).
  final bool puedeAvanzar;

  /// Mensaje opcional cuando [puedeAvanzar] es falso.
  final String? mensajeBloqueo;

  /// Callback ejecutado al editar el texto del monto recibido.
  final VoidCallback onMontoChanged;

  /// Callback al tocar un botón de monto rápido.
  final ValueChanged<double> onQuickAmount;

  /// Callback al cambiar el método de pago.
  final ValueChanged<MetodoPago> onMetodoChange;

  /// Callback para alternar la confirmación de vuelto.
  final VoidCallback onConfirmVuelto;
  final ValueChanged<String> onPaymentEventSelected;
  final String? selectedPaymentEventId;

  /// Callback para avanzar al Paso 2 (`2/2 · Comprobante`).
  final VoidCallback onSiguiente;

  /// Callback para cerrar el modal de cobro.
  final VoidCallback onCerrar;

  /// Crea la vista del Paso 1 de cobro.
  const PasoCobroView({
    super.key,
    required this.pos,
    required this.montoCtrl,
    required this.montoEditado,
    required this.vueltoConfirmado,
    required this.puedeAvanzar,
    required this.mensajeBloqueo,
    required this.onMontoChanged,
    required this.onQuickAmount,
    required this.onMetodoChange,
    required this.onConfirmVuelto,
    required this.onPaymentEventSelected,
    required this.selectedPaymentEventId,
    required this.onSiguiente,
    required this.onCerrar,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avisoColor =
        isDark ? TokensColor.advertenciaOscuro : TokensColor.advertenciaTexto;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCabecera(cs),
        const SizedBox(height: 8),
        _buildBloqueTotal(cs),
        const SizedBox(height: 12),
        SelectorPago(
          pos: pos,
          montoCtrl: montoCtrl,
          montoEditado: montoEditado,
          vueltoConfirmado: vueltoConfirmado,
          onMontoChanged: onMontoChanged,
          onQuickAmount: onQuickAmount,
          onMetodoChange: onMetodoChange,
          onConfirmVuelto: onConfirmVuelto,
          onPaymentEventSelected: onPaymentEventSelected,
          selectedPaymentEventId: selectedPaymentEventId,
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: puedeAvanzar ? onSiguiente : null,
            style: FilledButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
              shape: const RoundedRectangleBorder(borderRadius: TokensRadio.md),
            ),
            child: const Text(
              'Siguiente: Comprobante',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (!puedeAvanzar && mensajeBloqueo != null)
          _buildAvisoBloqueo(avisoColor),
      ],
    );
  }

  Widget _buildCabecera(ColorScheme cs) {
    return Row(
      children: [
        IconButton(
          onPressed: onCerrar,
          tooltip: 'Cerrar',
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.arrow_back, color: cs.onSurface),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            '1/2 · Cobro',
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBloqueTotal(ColorScheme cs) {
    final igvPct = pos.ivaRate * 100 ~/ 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'S/ ${pos.totalCobrar.toStringAsFixed(2)}',
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Incluye IGV $igvPct%',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildAvisoBloqueo(Color avisoColor) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        mensajeBloqueo!,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: avisoColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
