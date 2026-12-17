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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(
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
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isActive
                          ? TokensColor.primario
                          : TokensColor.superficie,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color:
                              isActive ? TokensColor.primario : TokensColor.borde),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                  color: TokensColor.primario
                                      .withValues(alpha: 0.2),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3))
                            ]
                          : [],
                    ),
                    child: Text(labels[m]!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color:
                                isActive ? Colors.white : TokensColor.textoSecundario,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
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
                  color: TokensColor.superficie,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: TokensColor.borde),
                ),
                width: 180,
                height: 220,
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_2, size: 120, color: TokensColor.textoPrimario),
                    SizedBox(height: 12),
                    Text('QR Estático Negocio',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: TokensColor.textoPrimario,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor:
                        vueltoConfirmado ? TokensColor.exito : TokensColor.primario,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(180, 44)),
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

        if (pos.metodoPago == MetodoPago.efectivo)
          _cashSection(),

        if (pos.metodoPago == MetodoPago.efectivo)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _resumenEfectivo(context),
          ),
      ],
    );
  }

  Widget _cashSection() {
    return _section(
      title: 'Cobro en efectivo',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Paso 1: escribe o toca un atajo de monto',
            style: TextStyle(color: TokensColor.textoMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _montoChip(label: 'Exacto', value: pos.totalCobrar),
              _montoChip(label: '+ 5', value: pos.totalCobrar + 5),
              _montoChip(label: '+ 10', value: pos.totalCobrar + 10),
              _montoChip(label: '+ 20', value: pos.totalCobrar + 20),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: montoCtrl,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: TokensColor.textoPrimario, fontSize: 20),
            onChanged: (_) => onMontoChanged(),
            decoration: const InputDecoration(
              labelText: 'Monto recibido',
              labelStyle: TextStyle(color: TokensColor.textoSecundario),
              prefixText: 'S/. ',
              prefixStyle: TextStyle(
                  color: TokensColor.primario,
                  fontWeight: FontWeight.bold,
                  fontSize: 20),
              enabledBorder:
                  UnderlineInputBorder(borderSide: BorderSide(color: TokensColor.borde)),
              focusedBorder:
                  UnderlineInputBorder(borderSide: BorderSide(color: TokensColor.bordeFoco)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resumenEfectivo(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TokensColor.superficieElevada,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: TokensColor.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rowResumen('Total', pos.totalCobrar),
          _rowResumen('Recibido', pos.montoRecibido),
          const SizedBox(height: 6),
          const Text('Vuelto calculado',
              style: TextStyle(color: TokensColor.textoSecundario, fontSize: 12)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('S/.${pos.vuelto.toStringAsFixed(2)}',
                style: const TextStyle(
                    color: TokensColor.exito,
                    fontSize: 44,
                    fontWeight: FontWeight.w900)),
          ),
          const SizedBox(height: 8),
          if (pos.vuelto > 0.009) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    vueltoConfirmado ? TokensColor.exito : TokensColor.primarioContenedor,
                foregroundColor: vueltoConfirmado ? Colors.white : TokensColor.primario,
              ),
              onPressed: onConfirmVuelto,
              icon: const Icon(Icons.handshake_outlined),
              label: Text(
                  vueltoConfirmado
                      ? 'Vuelto entregado'
                      : 'Confirmar entrega de vuelto',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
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

  Widget _section({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TokensColor.superficie,
        border: Border.all(color: TokensColor.borde),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  color: TokensColor.textoSecundario,
                  fontWeight: FontWeight.w600,
                  fontSize: 13)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _montoChip({required String label, required double value}) {
    return ActionChip(
      label: Text(label,
          style: const TextStyle(
              color: TokensColor.textoPrimario, fontWeight: FontWeight.w600)),
      backgroundColor: TokensColor.superficieElevada,
      side: const BorderSide(color: TokensColor.borde),
      onPressed: () => onQuickAmount(value),
    );
  }

  Widget _rowResumen(String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: TokensColor.textoSecundario, fontSize: 12)),
          Text('S/.${value.toStringAsFixed(2)}',
              style: const TextStyle(
                  color: TokensColor.textoPrimario, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
