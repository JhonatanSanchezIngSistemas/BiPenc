import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/servicios/servicio_foto_pedido.dart';
import 'package:bipenc/servicios/servicio_ocr.dart';
import 'package:bipenc/servicios/servicio_pedidos.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:flutter/material.dart';

import 'detalle/acciones_detalle_pedido.dart';
import 'detalle/encabezado_detalle_pedido.dart';
import 'detalle/gestor_foto_ocr_pedido.dart';
import 'detalle/seccion_acciones_pedido.dart';
import 'detalle/seccion_fotos_pedido.dart';
import 'detalle/seccion_info_pedido.dart';
import 'dialogos_finanzas_pedido.dart';

/// Modal inferior que muestra el detalle operativo, financiero y fotográfico de un pedido.
class ModalDetallesPedido extends StatefulWidget {
  /// Pedido seleccionado para inspección y gestión.
  final Pedido orden;

  /// Callback invocado tras cambios persistidos para refrescar la lista padre.
  final VoidCallback onActualizar;

  /// Crea el modal de detalle para [orden].
  const ModalDetallesPedido({
    super.key,
    required this.orden,
    required this.onActualizar,
  });

  @override
  State<ModalDetallesPedido> createState() => _ModalDetallesPedidoState();
}

class _ModalDetallesPedidoState extends State<ModalDetallesPedido> {
  final _service = ServicioPedidos();
  final _photoService = ServicioFotoPedido();
  final _ocrService = ServicioOcr();
  late final _gestorFotoOcr = GestorFotoOcrPedido(
    servicioPedidos: _service,
    servicioFoto: _photoService,
    servicioOcr: _ocrService,
  );

  late Pedido _orden = widget.orden;
  bool _isUploadingFoto = false;
  String _progresoProcesamiento = 'Subiendo...';
  bool _isPrinting = false;

  Future<void> _registrarAbono() async {
    final nuevoPagado = await DialogosFinanzasPedido.mostrarDialogoAbono(
      context: context,
      orden: _orden,
      service: _service,
    );
    if (nuevoPagado != null && mounted) {
      setState(() => _orden = _orden.copyWith(montoAdelantado: nuevoPagado));
      widget.onActualizar();
    }
  }

  Future<void> _editarFinanzasYContacto() async {
    final updated = await DialogosFinanzasPedido.mostrarDialogoEditarFinanzas(
      context: context,
      orden: _orden,
      service: _service,
    );
    if (updated != null && mounted) {
      setState(() => _orden = updated);
      widget.onActualizar();
    }
  }

  Future<void> _eliminarPedido() async {
    final deleted = await AccionesDetallePedido.confirmarYEliminar(
      context: context,
      orden: _orden,
      service: _service,
    );
    if (!deleted || !mounted) return;
    setState(() => _orden = _orden.copyWith(estado: 'CANCELADO'));
    widget.onActualizar();
  }

  Future<void> _marcarEntregado() async {
    final ok = await AccionesDetallePedido.marcarEntregado(
      orden: _orden,
      service: _service,
    );
    if (!ok || !mounted) return;
    setState(() {
      _orden = _orden.copyWith(
        estado: 'ENTREGADO',
        montoAdelantado: _orden.totalLista,
      );
    });
  }

  Future<void> _marcarPorCobrar() async {
    final ok = await AccionesDetallePedido.marcarPorCobrar(
      orden: _orden,
      service: _service,
    );
    if (!ok || !mounted) return;
    setState(() {
      _orden = _orden.copyWith(estado: 'PENDIENTE', montoAdelantado: 0);
    });
  }

  Future<void> _capturarYSubirFoto() async {
    final fotoUrl = await _gestorFotoOcr.capturarYSubirFoto(
      context: context,
      orden: _orden,
      estaMontado: () => mounted,
      onEstadoSubida: (subiendo) => setState(() => _isUploadingFoto = subiendo),
      onProgreso: (etapa) => setState(() => _progresoProcesamiento = etapa),
    );
    if (fotoUrl == null || !mounted) return;
    setState(() {
      _orden = _orden.copyWith(fotosUrls: [..._orden.fotosUrls, fotoUrl]);
    });
    widget.onActualizar();
  }

  Future<void> _imprimirLista() async {
    if (_isPrinting) return;
    if (_orden.fotosUrls.isNotEmpty) setState(() => _isPrinting = true);
    try {
      await AccionesDetallePedido.imprimirLista(
        context: context,
        orden: _orden,
      );
    } finally {
      if (mounted && _isPrinting) setState(() => _isPrinting = false);
    }
  }

  Future<void> _imprimirComandaAlistamiento() async {
    if (_isPrinting) return;
    setState(() => _isPrinting = true);
    try {
      await AccionesDetallePedido.imprimirComandaAlistamiento(
        context: context,
        orden: _orden,
      );
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  Future<void> _procesarEnPos() async {
    await AccionesDetallePedido.procesarEnPos(context, _orden);
    widget.onActualizar();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
    final isAdmin = ServicioSesion().rol == RolesApp.admin;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: keyboardHeight + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          EncabezadoDetallePedido(orden: _orden),
          const SizedBox(height: 24),
          SeccionInfoPedido(orden: _orden),
          const SizedBox(height: 24),
          SeccionAccionesPedido(
            orden: _orden,
            isAdmin: isAdmin,
            onCargarEnCaja: () =>
                AccionesDetallePedido.cargarEnCajaYCobrar(context, _orden),
            onLlamar: () => AccionesDetallePedido.llamarCliente(_orden),
            onWhatsApp: () => AccionesDetallePedido.enviarWhatsApp(_orden),
            onImprimirComanda: _imprimirComandaAlistamiento,
            onImprimirLista: _imprimirLista,
            onCompartir: () =>
                AccionesDetallePedido.compartirPrimeraFoto(_orden),
            onCapturarFoto: _capturarYSubirFoto,
            onMarcarPorCobrar: _marcarPorCobrar,
            onMarcarEntregado: _marcarEntregado,
            onProcesarPos: _procesarEnPos,
            onRegistrarAbono: _registrarAbono,
            onEditarFinanzas: _editarFinanzasYContacto,
            onEliminar: _eliminarPedido,
          ),
          const SizedBox(height: 24),
          SeccionFotosPedido(
            fotosUrls: _orden.fotosUrls,
            isUploading: _isUploadingFoto,
            progreso: _progresoProcesamiento,
            onCapturarFoto: _capturarYSubirFoto,
          ),
        ],
      ),
    );
  }
}
