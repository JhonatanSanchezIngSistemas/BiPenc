import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'selector_tipo_comprobante.dart';

/// Vista del Paso 2 (`2/2 · Comprobante`) del modal de cobro POS.
class PasoComprobanteView extends StatelessWidget {
  /// Total monetario a cobrar mostrado en la cabecera.
  final double totalCobrar;

  /// Tipo de comprobante seleccionado actualmente.
  final TipoComprobante tipoComprobante;

  /// Controlador del documento DNI o RUC.
  final TextEditingController docCtrl;

  /// Controlador del nombre o razón social.
  final TextEditingController nombreCtrl;

  /// Controla si en Nota de Venta se despliegan los campos de cliente.
  final bool mostrarDocEnNv;

  /// Indica si hay una búsqueda de documento en curso.
  final bool buscandoCliente;

  /// Indica si la emisión de la venta está procesándose.
  final bool isProcessing;

  /// Indica si el comprobante quedará pendiente de aprobación Admin.
  final bool requiereAprobacion;

  /// Estado visual de la última consulta DNI/RUC (`'OK'`, `'Error'` o null).
  final String? dniApiStatus;

  /// Callback para regresar al Paso 1 conservando el estado capturado.
  final VoidCallback onVolver;

  /// Callback al seleccionar Nota de Venta, Boleta o Factura.
  final ValueChanged<TipoComprobante> onTipoChanged;

  /// Callback para revelar los campos opcionales de documento en Nota de Venta.
  final VoidCallback onMostrarDocEnNv;

  /// Callback cuando cambia el texto del documento.
  final ValueChanged<String> onDocChanged;

  /// Callback para disparar búsqueda manual por documento.
  final VoidCallback onBuscarManual;

  /// Callback cuando cambia el texto del nombre o razón social.
  final ValueChanged<String> onNombreChanged;

  /// Callback para confirmar y emitir (o enviar a aprobación) la venta.
  final VoidCallback onCobrar;

  /// Crea la vista del Paso 2 de selección y emisión de comprobante.
  const PasoComprobanteView({
    super.key,
    required this.totalCobrar,
    required this.tipoComprobante,
    required this.docCtrl,
    required this.nombreCtrl,
    required this.mostrarDocEnNv,
    required this.buscandoCliente,
    required this.isProcessing,
    required this.requiereAprobacion,
    required this.dniApiStatus,
    required this.onVolver,
    required this.onTipoChanged,
    required this.onMostrarDocEnNv,
    required this.onDocChanged,
    required this.onBuscarManual,
    required this.onNombreChanged,
    required this.onCobrar,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mostrarCamposCliente =
        tipoComprobante != TipoComprobante.notaVenta ||
            mostrarDocEnNv ||
            docCtrl.text.trim().isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCabecera(cs),
        const SizedBox(height: 12),
        SelectorTipoComprobante(
          seleccionado: tipoComprobante,
          onChanged: onTipoChanged,
        ),
        const SizedBox(height: 12),
        if (!mostrarCamposCliente)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onMostrarDocEnNv,
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('Agregar DNI / RUC (opcional)'),
            ),
          )
        else ...[
          _buildFilaDocumento(context, cs),
          const SizedBox(height: 10),
          _buildCampoNombre(cs),
        ],
        const SizedBox(height: 16),
        _buildBotonConfirmar(cs),
      ],
    );
  }

  Widget _buildCabecera(ColorScheme cs) {
    return Row(
      children: [
        TextButton.icon(
          onPressed: isProcessing ? null : onVolver,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.arrow_back, size: 18),
          label: const Text('Atrás'),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            '2/2 · Comprobante',
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          'S/ ${totalCobrar.toStringAsFixed(2)}',
          style: TextStyle(
            color: cs.onSurfaceVariant,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildFilaDocumento(BuildContext context, ColorScheme cs) {
    final esFactura = tipoComprobante == TipoComprobante.factura;
    final boletaMayor =
        tipoComprobante == TipoComprobante.boleta && totalCobrar > 700.0;
    final labelDoc = esFactura
        ? 'RUC (11 dígitos)'
        : boletaMayor
            ? 'DNI obligatorio (8 dígitos)'
            : 'DNI / RUC';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: TextField(
            controller: docCtrl,
            keyboardType: TextInputType.number,
            maxLength: 11,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(
              color: cs.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: _inputDecoration(
              cs,
              labelText: labelDoc,
              counterText: '',
              suffixIcon: _buildEstadoApiIcon(context),
            ),
            onChanged: onDocChanged,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: FilledButton.tonal(
            onPressed: buscandoCliente ? null : onBuscarManual,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
            ),
            child: buscandoCliente
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: cs.primary,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    'Buscar',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildCampoNombre(ColorScheme cs) {
    return TextField(
      controller: nombreCtrl,
      textCapitalization: TextCapitalization.words,
      style: TextStyle(color: cs.onSurface),
      decoration: _inputDecoration(
        cs,
        labelText: 'Nombre / Razón Social',
        prefixIcon: Icon(Icons.person_outline, color: cs.primary, size: 18),
      ),
      onChanged: onNombreChanged,
    );
  }

  Widget _buildBotonConfirmar(ColorScheme cs) {
    return SizedBox(
      height: 52,
      child: FilledButton.icon(
        onPressed: isProcessing ? null : onCobrar,
        icon: isProcessing
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(
                requiereAprobacion
                    ? Icons.send_outlined
                    : Icons.check_circle_outline,
                size: 20,
              ),
        label: Text(
          isProcessing
              ? 'Procesando...'
              : requiereAprobacion
                  ? 'Enviar a aprobación'
                  : 'Confirmar y Emitir',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: requiereAprobacion ? cs.primary : TokensColor.exito,
          foregroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: TokensRadio.md),
        ),
      ),
    );
  }

  Widget? _buildEstadoApiIcon(BuildContext context) {
    if (dniApiStatus == null) return null;
    final ok = dniApiStatus == 'OK';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = ok
        ? (isDark ? const Color(0xFF4ADE80) : TokensColor.exito)
        : (isDark ? const Color(0xFFFBBF24) : TokensColor.advertencia);
    return Icon(
      ok ? Icons.verified_user_outlined : Icons.cloud_off_outlined,
      size: 18,
      color: color,
    );
  }

  InputDecoration _inputDecoration(
    ColorScheme cs, {
    required String labelText,
    String? counterText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    final border = OutlineInputBorder(
      borderRadius: TokensRadio.sm,
      borderSide: BorderSide(color: cs.outline),
    );
    return InputDecoration(
      labelText: labelText,
      isDense: true,
      counterText: counterText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: cs.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: TokensRadio.sm,
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
    );
  }
}
