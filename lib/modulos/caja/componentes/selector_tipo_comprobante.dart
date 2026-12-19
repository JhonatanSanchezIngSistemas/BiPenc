import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Selector compacto de tipo de comprobante (Nota de Venta, Boleta o Factura).
class SelectorTipoComprobante extends StatelessWidget {
  /// Tipo de comprobante seleccionado actualmente.
  final TipoComprobante seleccionado;

  /// Callback invocado al elegir un tipo de comprobante.
  final ValueChanged<TipoComprobante> onChanged;

  /// Crea el selector horizontal de comprobantes fiscales e internos.
  const SelectorTipoComprobante({
    super.key,
    required this.seleccionado,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const opciones = [
      (TipoComprobante.notaVenta, 'Nota de Venta', Icons.receipt_outlined),
      (TipoComprobante.boleta, 'Boleta', Icons.description_outlined),
      (TipoComprobante.factura, 'Factura', Icons.business_outlined),
    ];
    return Row(
      children: [
        for (var i = 0; i < opciones.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _buildBoton(
              cs: cs,
              tipo: opciones[i].$1,
              label: opciones[i].$2,
              icon: opciones[i].$3,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBoton({
    required ColorScheme cs,
    required TipoComprobante tipo,
    required String label,
    required IconData icon,
  }) {
    final activo = seleccionado == tipo;
    final fg = activo ? cs.onPrimary : cs.onSurface;
    return Material(
      color: activo ? cs.primary : cs.surface,
      borderRadius: TokensRadio.md,
      child: InkWell(
        borderRadius: TokensRadio.md,
        onTap: () => onChanged(tipo),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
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
                    fontSize: 12,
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
}
