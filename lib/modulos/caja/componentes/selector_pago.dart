import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Selector compacto de método de pago para el Paso 1 de [PanelCobro].
class SelectorPago extends StatelessWidget {
  final ProveedorCaja pos;
  final TextEditingController montoCtrl;
  final bool montoEditado;
  final bool vueltoConfirmado;
  final VoidCallback onMontoChanged;
  final void Function(double value) onQuickAmount;
  final void Function(MetodoPago metodo) onMetodoChange;
  final VoidCallback onConfirmVuelto;

  /// Crea el selector de método de pago sin scroll interno.
  const SelectorPago({
    super.key,
    required this.pos,
    required this.montoCtrl,
    required this.montoEditado,
    required this.vueltoConfirmado,
    required this.onMontoChanged,
    required this.onQuickAmount,
    required this.onMetodoChange,
    required this.onConfirmVuelto,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildMetodosRow(cs),
        const SizedBox(height: 12),
        if (pos.metodoPago == MetodoPago.efectivo) ...[
          _buildCashSection(cs),
          const SizedBox(height: 10),
          _buildVueltoRow(cs, isDark),
        ] else
          _buildMensajeDigital(cs, pos.metodoPago),
      ],
    );
  }

  Widget _buildMetodosRow(ColorScheme cs) {
    const opciones = [
      (MetodoPago.efectivo, 'Efectivo', Icons.payments_outlined),
      (MetodoPago.yapePlin, 'Yape/Plin', Icons.qr_code_2_outlined),
      (MetodoPago.tarjeta, 'Tarjeta', Icons.credit_card_outlined),
    ];
    return Row(
      children: [
        for (var i = 0; i < opciones.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _buildBotonMetodo(
              cs: cs,
              metodo: opciones[i].$1,
              label: opciones[i].$2,
              icon: opciones[i].$3,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBotonMetodo({
    required ColorScheme cs,
    required MetodoPago metodo,
    required String label,
    required IconData icon,
  }) {
    final activo = pos.metodoPago == metodo;
    final fg = activo ? cs.onPrimary : cs.onSurface;
    return Material(
      color: activo ? cs.primary : cs.surface,
      borderRadius: TokensRadio.md,
      child: InkWell(
        borderRadius: TokensRadio.md,
        onTap: () => onMetodoChange(metodo),
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: TokensRadio.md,
            border: Border.all(
              color: activo ? cs.primary : cs.outline,
              width: activo ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: fg,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCashSection(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: TokensRadio.md,
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildMontoField(cs),
          const SizedBox(height: 8),
          _buildChipsRapidos(cs),
        ],
      ),
    );
  }

  Widget _buildMontoField(ColorScheme cs) {
    return TextField(
      controller: montoCtrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      style: TextStyle(
        color: cs.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      onChanged: (_) => onMontoChanged(),
      decoration: InputDecoration(
        labelText: 'Monto recibido',
        hintText: pos.totalCobrar.toStringAsFixed(2),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        prefixText: 'S/ ',
        prefixStyle: TextStyle(
          color: cs.primary,
          fontWeight: FontWeight.w700,
          fontSize: 18,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: TokensRadio.sm,
          borderSide: BorderSide(color: cs.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: TokensRadio.sm,
          borderSide: BorderSide(color: cs.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: TokensRadio.sm,
          borderSide: BorderSide(color: cs.primary, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildChipsRapidos(ColorScheme cs) {
    final total = pos.totalCobrar;
    final atajos = [
      ('Exacto', total),
      ('+5', total + 5),
      ('+10', total + 10),
      ('+20', total + 20),
    ];
    return Row(
      children: [
        for (var i = 0; i < atajos.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _buildChipAtajo(cs, atajos[i].$1, atajos[i].$2),
          ),
        ],
      ],
    );
  }

  Widget _buildChipAtajo(ColorScheme cs, String label, double value) {
    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: TokensRadio.sm,
      child: InkWell(
        borderRadius: TokensRadio.sm,
        onTap: () => onQuickAmount(value),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: TokensRadio.sm,
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVueltoRow(ColorScheme cs, bool isDark) {
    final exitoColor = isDark ? const Color(0xFF4ADE80) : TokensColor.exito;
    final errorColor = isDark ? const Color(0xFFF87171) : TokensColor.error;
    final vuelto = pos.vuelto;
    final falta = montoEditado && vuelto < -0.009;
    final tieneVuelto = montoEditado && vuelto > 0.009;
    final textoValor = !montoEditado
        ? 'S/ 0.00'
        : falta
            ? 'Falta S/ ${(-vuelto).toStringAsFixed(2)}'
            : 'S/ ${vuelto.toStringAsFixed(2)}';
    final colorValor = !montoEditado
        ? cs.onSurfaceVariant
        : falta
            ? errorColor
            : exitoColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: TokensRadio.md,
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  falta ? 'Monto insuficiente' : 'Vuelto',
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    textoValor,
                    style: TextStyle(
                      color: colorValor,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (tieneVuelto) _buildCheckVuelto(cs, exitoColor),
          if (montoEditado && !falta && !tieneVuelto)
            _buildEtiquetaExacto(exitoColor),
        ],
      ),
    );
  }

  Widget _buildCheckVuelto(ColorScheme cs, Color exitoColor) {
    return Material(
      color: vueltoConfirmado
          ? exitoColor.withValues(alpha: 0.14)
          : cs.surface,
      borderRadius: TokensRadio.sm,
      child: InkWell(
        borderRadius: TokensRadio.sm,
        onTap: onConfirmVuelto,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: TokensRadio.sm,
            border: Border.all(
              color: vueltoConfirmado ? exitoColor : cs.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                vueltoConfirmado
                    ? Icons.check_box
                    : Icons.check_box_outline_blank,
                size: 18,
                color: vueltoConfirmado ? exitoColor : cs.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                vueltoConfirmado ? 'Confirmado' : 'Confirmar vuelto',
                style: TextStyle(
                  color: vueltoConfirmado ? exitoColor : cs.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEtiquetaExacto(Color exitoColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_outline, size: 16, color: exitoColor),
        const SizedBox(width: 4),
        Text(
          'Exacto',
          style: TextStyle(
            color: exitoColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildMensajeDigital(ColorScheme cs, MetodoPago metodo) {
    final esYape = metodo == MetodoPago.yapePlin;
    final texto = esYape
        ? 'Confirma recepción en Yape/Plin antes de avanzar'
        : 'Confirma aprobación en el terminal POS antes de avanzar';
    final icono = esYape ? Icons.qr_code_2_outlined : Icons.credit_card_outlined;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: TokensRadio.md,
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icono, size: 28, color: cs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
