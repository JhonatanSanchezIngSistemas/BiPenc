import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_pedidos.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'selector_pago.dart';

/// Modal de cobro POS en 2 pasos compactos sin scroll (Cobro y Comprobante).
class PanelCobro extends StatefulWidget {
  final ProveedorCaja pos;

  /// Crea el panel de cobro vinculado al estado [pos] de Caja.
  const PanelCobro({super.key, required this.pos});

  @override
  State<PanelCobro> createState() => _PanelCobroState();
}

class _PanelCobroState extends State<PanelCobro> {
  final _montoCtrl = TextEditingController();
  final _docCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  int _paso = 0;
  TipoComprobante _tipoComprobante = TipoComprobante.notaVenta;
  bool _mostrarDocEnNv = false;
  String? _nombreCliente;
  bool _isProcessing = false;
  String? _dniApiStatus;
  bool _vueltoConfirmado = false;
  bool _montoEditado = false;

  bool get _buscandoCliente => widget.pos.isLoadingDocument;
  bool get _esEfectivo => widget.pos.metodoPago == MetodoPago.efectivo;
  bool get _requiereAprobacion =>
      _tipoComprobante != TipoComprobante.notaVenta &&
      ServicioSesion().rol != RolesApp.admin;

  String _sanitizeDocumento(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

  double? _parseMonto() => double.tryParse(_montoCtrl.text.replaceAll(',', '.'));

  @override
  void initState() {
    super.initState();
    final esEfectivo = widget.pos.metodoPago == MetodoPago.efectivo;
    _montoEditado = !esEfectivo;
    _vueltoConfirmado = !esEfectivo;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncVueltoFlag();
    });
  }

  @override
  void dispose() {
    _montoCtrl.dispose();
    _docCtrl.dispose();
    _nombreCtrl.dispose();
    super.dispose();
  }

  Future<void> _buscarCliente(String doc) async {
    setState(() {
      _dniApiStatus = null;
      _nombreCliente = null;
    });
    await widget.pos.buscarDocumentoCliente(doc);
    final cliente = widget.pos.clienteActivo;
    if (!mounted) return;
    if (cliente != null) {
      _nombreCliente = cliente.nombre;
      if (!cliente.nombre.contains('(Sin Conexión)') ||
          _nombreCtrl.text.trim().isEmpty) {
        _nombreCtrl.text = cliente.nombre;
      }
      _dniApiStatus = 'OK';
    } else {
      _dniApiStatus = 'Error';
    }
    setState(() {});
  }

  bool _puedeAvanzarPaso1() {
    if (widget.pos.items.isEmpty) return false;
    if (!_esEfectivo) return true;
    final monto = _parseMonto();
    if (!_montoEditado || monto == null) return false;
    if (monto < widget.pos.totalCobrar - 0.009) return false;
    return widget.pos.vuelto <= 0.009 || _vueltoConfirmado;
  }

  String? _mensajeBloqueoPaso1() {
    if (widget.pos.items.isEmpty) return 'El carrito está vacío.';
    if (!_esEfectivo) return null;
    if (!_montoEditado) return 'Ingresa el monto recibido para continuar.';
    final monto = _parseMonto() ?? 0;
    if (monto < widget.pos.totalCobrar - 0.009) {
      final falta = widget.pos.totalCobrar - monto;
      return 'Falta S/ ${falta.toStringAsFixed(2)} para cubrir el total.';
    }
    if (widget.pos.vuelto > 0.009 && !_vueltoConfirmado) {
      return 'Confirma el vuelto antes de avanzar.';
    }
    return null;
  }

  void _avanzarAComprobante() {
    final monto = _parseMonto();
    if (_esEfectivo && monto != null) widget.pos.setMontoRecibido(monto);
    final bloqueo = _mensajeBloqueoPaso1();
    if (bloqueo != null) {
      _mostrarSnack(bloqueo, TokensColor.advertencia);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _paso = 1);
  }

  void _volverACobro() {
    FocusScope.of(context).unfocus();
    setState(() => _paso = 0);
  }

  String? _validarComprobanteSunat(String docLimpio, String? nombreFinal) {
    if (_tipoComprobante == TipoComprobante.factura && docLimpio.length != 11) {
      return 'Para Factura Electrónica se requiere RUC de 11 dígitos';
    }
    final boletaMayor = _tipoComprobante == TipoComprobante.boleta &&
        widget.pos.totalCobrar > 700.0;
    if (boletaMayor && docLimpio.length != 8) {
      return 'Por norma SUNAT, ventas > S/ 700 requieren DNI obligatorio';
    }
    final exigeNombre =
        _tipoComprobante == TipoComprobante.factura || boletaMayor;
    if (exigeNombre && (nombreFinal == null || nombreFinal.trim().isEmpty)) {
      return 'Ingresa el Nombre o Razón Social del cliente';
    }
    return null;
  }

  Future<void> _cobrar() async {
    if (_isProcessing) return;
    final monto = _parseMonto();
    if (_esEfectivo && monto != null) widget.pos.setMontoRecibido(monto);

    if (!widget.pos.canCheckout) {
      final faltante = widget.pos.totalCobrar - (monto ?? 0);
      final msg = faltante > 0
          ? 'Monto insuficiente — faltan S/ ${faltante.toStringAsFixed(2)}'
          : 'El carrito está vacío';
      _mostrarSnack(msg, TokensColor.error);
      return;
    }

    final docLimpio = _sanitizeDocumento(_docCtrl.text);
    final nombreManual = _nombreCtrl.text.trim();
    final nombreFinal = nombreManual.isNotEmpty ? nombreManual : _nombreCliente;
    final errorSunat = _validarComprobanteSunat(docLimpio, nombreFinal);
    if (errorSunat != null) {
      _mostrarSnack(errorSunat, TokensColor.advertencia);
      return;
    }

    setState(() => _isProcessing = true);
    try {
      await _ejecutarVenta(docLimpio, nombreFinal);
    } catch (e) {
      RegistroApp.error('Error al procesar cobro: $e', tag: 'POS');
      if (mounted) {
        setState(() => _isProcessing = false);
        _mostrarSnack('Error al procesar: $e', TokensColor.error);
      }
    }
  }

  Future<void> _ejecutarVenta(String docLimpio, String? nombreFinal) async {
    final venta = await widget.pos.procesarVenta(
      tipo: _tipoComprobante,
      docCliente: docLimpio.isNotEmpty ? docLimpio : null,
      nombreCliente: nombreFinal,
    );
    if (venta == null) {
      if (mounted) setState(() => _isProcessing = false);
      return;
    }
    final pedidoId = widget.pos.orderListId;
    if (pedidoId != null) {
      unawaited(ServicioPedidos().completarConVenta(
        orderId: pedidoId,
        correlativoComprobante: venta.correlativo ?? venta.id,
        estadoFallback: 'ENTREGADO',
      ));
    }
    if (mounted) Navigator.pop(context, venta);
  }

  void _mostrarSnack(String mensaje, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: color),
    );
  }

  void _onMetodoChange(MetodoPago metodo) {
    widget.pos.setMetodoPago(metodo);
    if (metodo == MetodoPago.efectivo) {
      _montoEditado = _montoCtrl.text.trim().isNotEmpty;
      _syncVueltoFlag();
    } else {
      _vueltoConfirmado = true;
      _montoEditado = true;
    }
    setState(() {});
  }

  void _syncVueltoFlag() {
    if (!_esEfectivo) {
      _vueltoConfirmado = true;
      return;
    }
    final monto = _parseMonto() ?? 0;
    widget.pos.setMontoRecibido(monto);
    _vueltoConfirmado = false;
  }

  void _onBuscarManual() {
    final doc = _sanitizeDocumento(_docCtrl.text);
    if (doc.length == 8 || doc.length == 11) {
      _buscarCliente(doc);
    } else if (doc.isNotEmpty) {
      _mostrarSnack('Ingresa un DNI (8) o RUC (11) válido', TokensColor.advertencia);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHandle(cs),
            const SizedBox(height: 8),
            if (_paso == 0) _buildPasoCobro(cs) else _buildPasoComprobante(cs),
          ],
        ),
      ),
    );
  }

  Widget _buildHandle(ColorScheme cs) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: cs.outlineVariant,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildPasoCobro(ColorScheme cs) {
    final puedeAvanzar = _puedeAvanzarPaso1();
    final aviso = _mensajeBloqueoPaso1();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avisoColor =
        isDark ? const Color(0xFFFBBF24) : TokensColor.advertenciaTexto;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCabeceraCobro(cs),
        const SizedBox(height: 8),
        _buildBloqueTotal(cs),
        const SizedBox(height: 12),
        SelectorPago(
          pos: widget.pos,
          montoCtrl: _montoCtrl,
          montoEditado: _montoEditado,
          vueltoConfirmado: _vueltoConfirmado,
          onMontoChanged: () {
            _montoEditado = _montoCtrl.text.trim().isNotEmpty;
            _syncVueltoFlag();
            setState(() {});
          },
          onQuickAmount: (value) {
            _montoCtrl.text = value.toStringAsFixed(2);
            _montoCtrl.selection =
                TextSelection.collapsed(offset: _montoCtrl.text.length);
            _montoEditado = true;
            _syncVueltoFlag();
            setState(() {});
          },
          onMetodoChange: _onMetodoChange,
          onConfirmVuelto: () =>
              setState(() => _vueltoConfirmado = !_vueltoConfirmado),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: puedeAvanzar ? _avanzarAComprobante : null,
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
        if (!puedeAvanzar && aviso != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              aviso,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: avisoColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCabeceraCobro(ColorScheme cs) {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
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
    final total = widget.pos.totalCobrar;
    final igvPct = widget.pos.ivaRate * 100 ~/ 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'S/ ${total.toStringAsFixed(2)}',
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

  Widget _buildPasoComprobante(ColorScheme cs) {
    final mostrarCamposCliente = _tipoComprobante != TipoComprobante.notaVenta ||
        _mostrarDocEnNv ||
        _docCtrl.text.trim().isNotEmpty;
    final requiereAprob = _requiereAprobacion;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCabeceraComprobante(cs),
        const SizedBox(height: 12),
        _buildSelectorComprobante(cs),
        const SizedBox(height: 12),
        if (!mostrarCamposCliente)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _mostrarDocEnNv = true),
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('Agregar DNI / RUC (opcional)'),
            ),
          )
        else ...[
          _buildFilaDocumento(cs),
          const SizedBox(height: 10),
          _buildCampoNombre(cs),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: _isProcessing ? null : _cobrar,
            icon: _isProcessing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    requiereAprob
                        ? Icons.send_outlined
                        : Icons.check_circle_outline,
                    size: 20,
                  ),
            label: Text(
              _isProcessing
                  ? 'Procesando...'
                  : requiereAprob
                      ? 'Enviar a aprobación'
                      : 'Confirmar y Emitir',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor:
                  requiereAprob ? cs.primary : TokensColor.exito,
              foregroundColor: Colors.white,
              shape: const RoundedRectangleBorder(borderRadius: TokensRadio.md),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCabeceraComprobante(ColorScheme cs) {
    return Row(
      children: [
        TextButton.icon(
          onPressed: _isProcessing ? null : _volverACobro,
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
          'S/ ${widget.pos.totalCobrar.toStringAsFixed(2)}',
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

  Widget _buildSelectorComprobante(ColorScheme cs) {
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
            child: _buildBotonComprobante(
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

  Widget _buildBotonComprobante({
    required ColorScheme cs,
    required TipoComprobante tipo,
    required String label,
    required IconData icon,
  }) {
    final activo = _tipoComprobante == tipo;
    final fg = activo ? cs.onPrimary : cs.onSurface;
    return Material(
      color: activo ? cs.primary : cs.surface,
      borderRadius: TokensRadio.md,
      child: InkWell(
        borderRadius: TokensRadio.md,
        onTap: () => setState(() => _tipoComprobante = tipo),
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

  Widget _buildFilaDocumento(ColorScheme cs) {
    final esFactura = _tipoComprobante == TipoComprobante.factura;
    final boletaMayor = _tipoComprobante == TipoComprobante.boleta &&
        widget.pos.totalCobrar > 700.0;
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
            controller: _docCtrl,
            keyboardType: TextInputType.number,
            maxLength: 11,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(
              color: cs.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText: labelDoc,
              isDense: true,
              counterText: '',
              filled: true,
              fillColor: cs.surfaceContainerHighest,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              suffixIcon: _buildEstadoApiIcon(),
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
            onChanged: _onDocChanged,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: FilledButton.tonal(
            onPressed: _buscandoCliente ? null : _onBuscarManual,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
            ),
            child: _buscandoCliente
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

  Widget? _buildEstadoApiIcon() {
    if (_dniApiStatus == null) return null;
    final ok = _dniApiStatus == 'OK';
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

  void _onDocChanged(String value) {
    final clean = _sanitizeDocumento(value);
    if (clean.length == 8 || clean.length == 11) {
      _docCtrl.text = clean;
      _docCtrl.selection = TextSelection.collapsed(offset: clean.length);
      _buscarCliente(clean);
    } else if (_nombreCliente != null || _dniApiStatus != null) {
      setState(() {
        _nombreCliente = null;
        _dniApiStatus = null;
      });
    }
  }

  Widget _buildCampoNombre(ColorScheme cs) {
    return TextField(
      controller: _nombreCtrl,
      textCapitalization: TextCapitalization.words,
      style: TextStyle(color: cs.onSurface),
      decoration: InputDecoration(
        labelText: 'Nombre / Razón Social',
        isDense: true,
        prefixIcon: Icon(Icons.person_outline, color: cs.primary, size: 18),
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
      onChanged: (v) => _nombreCliente = v.trim().isEmpty ? null : v.trim(),
    );
  }
}
