import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// REFACTOR: Selector de método de pago y captura de montos.
class SelectorPago extends StatelessWidget {
  final ProveedorCaja pos;
  final TextEditingController montoCtrl;
  final bool montoEditado;
  final bool vueltoConfirmado;
  final bool requiereConfirmacionVuelto;
  final VoidCallback onMontoChanged;
  final void Function(double value) onQuickAmount;
  final void Function(MetodoPago metodo) onMetodoChange;
  final VoidCallback onConfirmVuelto;

  const SelectorPago({
    super.key,
    required this.pos,
    required this.montoCtrl,
    required this.montoEditado,
    required this.vueltoConfirmado,
    required this.requiereConfirmacionVuelto,
    required this.onMontoChanged,
    required this.onQuickAmount,
    required this.onMetodoChange,
    required this.onConfirmVuelto,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(
          cs: cs,
          title: 'Método de pago',
          child: Row(
            children: MetodoPago.values.map((m) {
              final labels = {
                MetodoPago.efectivo: '💵 Efectivo',
                MetodoPago.yapePlin: '📱 Yape/Plin',
                MetodoPago.tarjeta: '💳 Tarjeta'
              };
              final isActive = pos.metodoPago == m;
              return Expanded(
                child: GestureDetector(
                  onTap: () => onMetodoChange(m),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOut,
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isActive ? cs.primary : cs.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isActive ? cs.primary : cs.outline,
                      ),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: cs.primary.withValues(alpha: 0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              )
                            ]
                          : [],
                    ),
                    child: Text(
                      labels[m]!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isActive ? cs.onPrimary : cs.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        if (pos.metodoPago == MetodoPago.yapePlin)
          Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.outline),
                ),
                width: 180,
                height: 220,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_2, size: 120, color: cs.onSurface),
                    const SizedBox(height: 12),
                    Text(
                      'QR Estático Negocio',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      vueltoConfirmado ? TokensColor.exito : cs.primary,
                  foregroundColor:
                      vueltoConfirmado ? Colors.white : cs.onPrimary,
                  minimumSize: const Size(180, 48),
                ),
                onPressed: onConfirmVuelto,
                icon: Icon(vueltoConfirmado
                    ? Icons.verified
                    : Icons.check_circle_outline),
                label: Text(vueltoConfirmado
                    ? 'Pago visual verificado'
                    : 'Confirmar pago visual'),
              ),
              const SizedBox(height: 12),
            ],
          ),

        if (pos.metodoPago == MetodoPago.efectivo) _cashSection(cs),

        if (pos.metodoPago == MetodoPago.efectivo)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _resumenEfectivo(cs),
          ),
      ],
    );
  }

  Widget _cashSection(ColorScheme cs) {
    return _section(
      cs: cs,
      title: 'Cobro en efectivo',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Paso 1: escribe o toca un atajo de monto',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _montoChip(cs: cs, label: 'Exacto', value: pos.totalCobrar),
              _montoChip(cs: cs, label: '+ 5', value: pos.totalCobrar + 5),
              _montoChip(cs: cs, label: '+ 10', value: pos.totalCobrar + 10),
              _montoChip(cs: cs, label: '+ 20', value: pos.totalCobrar + 20),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: montoCtrl,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            style: TextStyle(color: cs.onSurface, fontSize: 20),
            onChanged: (_) => onMontoChanged(),
            decoration: InputDecoration(
              labelText: 'Monto recibido',
              labelStyle: TextStyle(color: cs.onSurfaceVariant),
              prefixText: 'S/. ',
              prefixStyle: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: cs.outline),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: cs.primary, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resumenEfectivo(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rowResumen(cs, 'Total', pos.totalCobrar),
          _rowResumen(cs, 'Recibido', pos.montoRecibido),
          const SizedBox(height: 6),
          Text(
            'Vuelto calculado',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'S/.${pos.vuelto.toStringAsFixed(2)}',
              style: const TextStyle(
                color: TokensColor.exito,
                fontSize: 44,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (pos.vuelto > 0.009) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    vueltoConfirmado ? TokensColor.exito : cs.primaryContainer,
                foregroundColor:
                    vueltoConfirmado ? Colors.white : cs.onPrimaryContainer,
                minimumSize: const Size(double.infinity, 48),
              ),
              onPressed: onConfirmVuelto,
              icon: const Icon(Icons.handshake_outlined),
              label: Text(
                vueltoConfirmado
                    ? 'Vuelto entregado'
                    : 'Confirmar entrega de vuelto',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ] else ...[
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline,
                    size: 16, color: TokensColor.exito),
                SizedBox(width: 6),
                Text('Pago exacto — sin vuelto',
                    style: TextStyle(color: TokensColor.exito, fontSize: 12)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _section({
    required ColorScheme cs,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border.all(color: cs.outline),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _montoChip({
    required ColorScheme cs,
    required String label,
    required double value,
  }) {
    return ActionChip(
      label: Text(
        label,
        style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w600),
      ),
      backgroundColor: cs.surfaceContainerHighest,
      side: BorderSide(color: cs.outline),
      onPressed: () => onQuickAmount(value),
    );
  }

  Widget _rowResumen(ColorScheme cs, String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          Text(
            'S/.${value.toStringAsFixed(2)}',
            style: TextStyle(
              color: cs.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
