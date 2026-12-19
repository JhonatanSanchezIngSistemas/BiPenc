import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_yape.dart';
import 'package:bipenc/servicios/yape_qr_helper.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/ui/modales/modal_escaner.dart';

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
  final ValueChanged<String>? onPaymentEventSelected;
  final String? selectedPaymentEventId;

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
    this.onPaymentEventSelected,
    this.selectedPaymentEventId,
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
          _buildMensajeDigital(context, cs, pos.metodoPago),
        if (selectedPaymentEventId != null &&
            pos.metodoPago == MetodoPago.yapePlin)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Pago recibido seleccionado',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: cs.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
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
    final exitoColor = TokensColor.exitoPara(isDark);
    final errorColor = TokensColor.errorPara(isDark);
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
      color: vueltoConfirmado ? exitoColor.withValues(alpha: 0.14) : cs.surface,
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

  Widget _buildMensajeDigital(
    BuildContext context,
    ColorScheme cs,
    MetodoPago metodo,
  ) {
    final esYape = metodo == MetodoPago.yapePlin;
    final texto = esYape
        ? 'Confirma recepción en Yape/Plin antes de avanzar'
        : 'Confirma aprobación en el terminal POS antes de avanzar';
    final icono =
        esYape ? Icons.qr_code_2_outlined : Icons.credit_card_outlined;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
          if (esYape) ...[
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: () => _mostrarQrYape(context),
              icon: const Icon(Icons.qr_code_2, size: 18),
              label: const Text('QR Yape'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _mostrarQrYape(BuildContext context) async {
    final baseQr = await _obtenerQrBase(context);
    if (!context.mounted || baseQr == null) return;
    final selectedId = await _abrirDialogoQr(context, baseQr);
    if (selectedId != null && context.mounted) {
      onPaymentEventSelected?.call(selectedId);
    }
  }

  Future<String?> _obtenerQrBase(BuildContext context) async {
    final storedQr = await YapeQrHelper.obtenerQrBase();
    if (!context.mounted || storedQr != null) return storedQr;
    final scanned = await openScanner(
      context,
      title: 'Escanear QR base de Yape',
    );
    if (!context.mounted || scanned == null || scanned.trim().isEmpty) {
      return null;
    }
    await YapeQrHelper.guardarQrBase(scanned);
    return scanned.trim();
  }

  Future<String?> _abrirDialogoQr(
    BuildContext context,
    String baseQr,
  ) {
    final dynamicQr = YapeQrHelper.construirQrDinamico(baseQr, pos.totalCobrar);
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => _QrYapePaymentDialog(
        qr: dynamicQr,
        total: pos.totalCobrar,
        onChangeQr: () => _cambiarQrBase(dialogContext, context),
      ),
    );
  }

  Future<void> _cambiarQrBase(
    BuildContext dialogContext,
    BuildContext context,
  ) async {
    Navigator.pop(dialogContext);
    final scanned = await openScanner(
      context,
      title: 'Actualizar QR base de Yape',
    );
    if (scanned == null || scanned.trim().isEmpty) return;
    await YapeQrHelper.guardarQrBase(scanned);
  }
}

class _QrYapePaymentDialog extends StatelessWidget {
  const _QrYapePaymentDialog({
    required this.qr,
    required this.total,
    required this.onChangeQr,
  });

  final String qr;
  final double total;
  final VoidCallback onChangeQr;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Yape • S/ ${total.toStringAsFixed(2)}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: QrImageView(data: qr, size: 220),
              ),
              const SizedBox(height: 10),
              const Text(
                'Escanea desde Yape o Plin para cobrar el monto exacto.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              _PaymentEventOptions(total: total),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: onChangeQr,
            child: const Text('Cambiar QR'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Listo'),
          ),
        ],
      );
}

class _PaymentEventOptions extends StatefulWidget {
  const _PaymentEventOptions({required this.total});

  final double total;

  @override
  State<_PaymentEventOptions> createState() => _PaymentEventOptionsState();
}

class _PaymentEventOptionsState extends State<_PaymentEventOptions> {
  late final Stream<List<Map<String, dynamic>>> _events =
      ServicioYape.streamPaymentEventsDelDia(DateTime.now());

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<List<Map<String, dynamic>>>(
        stream: _events,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text('No se pudieron cargar los pagos recibidos.');
          }
          final events = snapshot.data ?? const [];
          if (events.isEmpty) return const Text('Esperando pago recibido…');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pagos recibidos hoy',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final event in events) _buildEventButton(context, event),
            ],
          );
        },
      );

  Widget _buildEventButton(
    BuildContext context,
    Map<String, dynamic> event,
  ) {
    final compatible =
        ServicioYape.montosCoincidenPaymentEvent(event['monto'], widget.total);
    final amount = (event['monto'] as num?)?.toDouble() ?? 0;
    final sender = (event['remitente'] ?? 'Cliente').toString();
    final wallet = (event['wallet'] ?? 'Pago').toString();
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text('$sender · $wallet', maxLines: 1),
      subtitle: Text('S/ ${amount.toStringAsFixed(2)}'),
      trailing: Icon(
        compatible ? Icons.check_circle_outline : Icons.block_outlined,
      ),
      enabled: compatible,
      onTap: compatible
          ? () => Navigator.pop(context, event['id']?.toString())
          : null,
    );
  }
}
