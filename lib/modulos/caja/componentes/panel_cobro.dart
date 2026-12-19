import 'dart:async';
import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_pedidos.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'paso_cobro_view.dart';
import 'paso_comprobante_view.dart';

/// Modal de cobro POS en 2 pasos compactos sin scroll (Cobro y Comprobante).
class PanelCobro extends StatefulWidget {
  /// Proveedor de estado de caja.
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
  String? _paymentEventId;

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
    widget.pos.setPaymentEventId(null);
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
    } catch (e, st) {
      RegistroApp.error('Error al procesar cobro: $e', tag: 'POS', error: e, stackTrace: st);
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
    widget.pos.setMontoRecibido(_parseMonto() ?? 0);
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
            if (_paso == 0) _buildPasoCobro() else _buildPasoComprobante(),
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

  Widget _buildPasoCobro() {
    return PasoCobroView(
      pos: widget.pos,
      montoCtrl: _montoCtrl,
      montoEditado: _montoEditado,
      vueltoConfirmado: _vueltoConfirmado,
      puedeAvanzar: _puedeAvanzarPaso1(),
      mensajeBloqueo: _mensajeBloqueoPaso1(),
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
      onPaymentEventSelected: (id) {
        _paymentEventId = id;
        widget.pos.setPaymentEventId(id);
        setState(() {});
      },
      selectedPaymentEventId: _paymentEventId,
      onSiguiente: _avanzarAComprobante,
      onCerrar: () => Navigator.pop(context),
    );
  }

  Widget _buildPasoComprobante() {
    return PasoComprobanteView(
      totalCobrar: widget.pos.totalCobrar,
      tipoComprobante: _tipoComprobante,
      docCtrl: _docCtrl,
      nombreCtrl: _nombreCtrl,
      mostrarDocEnNv: _mostrarDocEnNv,
      buscandoCliente: _buscandoCliente,
      isProcessing: _isProcessing,
      requiereAprobacion: _requiereAprobacion,
      dniApiStatus: _dniApiStatus,
      onVolver: _volverACobro,
      onTipoChanged: (tipo) => setState(() => _tipoComprobante = tipo),
      onMostrarDocEnNv: () => setState(() => _mostrarDocEnNv = true),
      onDocChanged: _onDocChanged,
      onBuscarManual: _onBuscarManual,
      onNombreChanged: (v) => _nombreCliente = v.trim().isEmpty ? null : v.trim(),
      onCobrar: _cobrar,
    );
  }
}
