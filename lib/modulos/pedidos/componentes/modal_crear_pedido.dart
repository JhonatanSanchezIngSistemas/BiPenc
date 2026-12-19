import 'package:bipenc/servicios/servicio_pedidos.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';

import 'crear/campos_datos_pedido.dart';
import 'crear/dialogo_pedido_creado.dart';
import 'crear/estilos_crear_pedido.dart';
import 'crear/seccion_recojo_pedido.dart';

/// Modal inferior para registrar una nueva lista de pedidos.
class ModalCrearPedido extends StatefulWidget {
  /// Callback ejecutado luego de crear exitosamente un pedido.
  final VoidCallback onCreated;

  /// Crea el modal de alta de pedidos.
  const ModalCrearPedido({super.key, required this.onCreated});

  @override
  State<ModalCrearPedido> createState() => _ModalCrearPedidoState();
}

class _ModalCrearPedidoState extends State<ModalCrearPedido> {
  final _service = ServicioPedidos();
  final _clienteCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _totalCtrl = TextEditingController();
  final _pagadoCtrl = TextEditingController();
  final _bultosCtrl = TextEditingController();
  final _horaCtrl = TextEditingController();
  final _notasCtrl = TextEditingController();
  String? _destinatario; // NIÑO / NIÑA / null
  late DateTime _fechaRecojo = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _horaRecojo = TimeOfDay.now();
  List<String> _responsablesDisponibles = const [];
  final Set<String> _responsablesSeleccionados = <String>{};
  bool _isCreating = false;
  bool _horaInicializada = false;

  @override
  void initState() {
    super.initState();
    _cargarResponsables();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_horaInicializada) {
      _horaCtrl.text = _horaRecojo.format(context);
      _horaInicializada = true;
    }
  }

  Future<void> _cargarResponsables() async {
    final users = await _service.getResponsablesDisponibles();
    if (!mounted) return;
    setState(() => _responsablesDisponibles = users);
  }

  @override
  void dispose() {
    _clienteCtrl.dispose();
    _telefonoCtrl.dispose();
    _totalCtrl.dispose();
    _pagadoCtrl.dispose();
    _notasCtrl.dispose();
    _bultosCtrl.dispose();
    _horaCtrl.dispose();
    super.dispose();
  }

  _DatosFormularioPedido? _validarEntradas() {
    final nombre = _clienteCtrl.text.trim();
    if (nombre.isEmpty) {
      DialogoPedidoCreado.mostrarError(context, 'Ingresa nombre del cliente');
      return null;
    }
    final total = double.tryParse(_totalCtrl.text.replaceAll(',', '.')) ?? 0;
    final pagado = double.tryParse(_pagadoCtrl.text.replaceAll(',', '.')) ?? 0;
    if (total <= 0) {
      DialogoPedidoCreado.mostrarError(context, 'Ingresa total válido (S/.)');
      return null;
    }
    if (pagado < 0 || pagado > total) {
      DialogoPedidoCreado.mostrarError(
        context,
        'El pagado debe estar entre 0 y el total',
      );
      return null;
    }
    return _DatosFormularioPedido(nombre: nombre, total: total, pagado: pagado);
  }

  Future<void> _crearPedido() async {
    if (_isCreating) return;
    final datos = _validarEntradas();
    if (datos == null) return;

    setState(() => _isCreating = true);
    try {
      await _persistirPedido(datos);
    } catch (e, st) {
      RegistroApp.error(
        'Error creando pedido',
        tag: 'PEDIDOS',
        error: e,
        stackTrace: st,
      );
      if (mounted) DialogoPedidoCreado.mostrarError(context, 'Error: $e');
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  Future<void> _persistirPedido(_DatosFormularioPedido datos) async {
    final notasTrim = _notasCtrl.text.trim();
    final created = await _service.createPedido(
      clienteNombre: datos.nombre,
      montoAdelantado: datos.pagado,
      totalLista: datos.total,
      telefono: _telefonoCtrl.text.trim(),
      responsable: _responsablesSeleccionados.join(', '),
      bultos: int.tryParse(_bultosCtrl.text.trim()),
      destinatario: _destinatario,
      fechaRecojo: EstilosCrearPedido.combinarFechaHora(
        _fechaRecojo,
        _horaRecojo,
      ),
      notas: notasTrim.isEmpty ? null : notasTrim,
    );
    if (!mounted) return;
    if (created == null) {
      DialogoPedidoCreado.mostrarError(context, 'No se pudo crear el pedido');
      return;
    }
    DialogoPedidoCreado.mostrarExito(context);
    widget.onCreated();
    DialogoPedidoCreado.mostrarIrAPos(context, created);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, keyboardHeight + 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Crear Lista de Pedidos',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          CamposDatosPedido(
            clienteCtrl: _clienteCtrl,
            telefonoCtrl: _telefonoCtrl,
            totalCtrl: _totalCtrl,
            pagadoCtrl: _pagadoCtrl,
            bultosCtrl: _bultosCtrl,
            notasCtrl: _notasCtrl,
            destinatario: _destinatario,
            onDestinatarioChanged: (v) => setState(() => _destinatario = v),
            responsablesDisponibles: _responsablesDisponibles,
            responsablesSeleccionados: _responsablesSeleccionados,
            onResponsablesChanged: (nuevos) => setState(() {
              _responsablesSeleccionados
                ..clear()
                ..addAll(nuevos);
            }),
          ),
          const SizedBox(height: 16),
          SeccionRecojoPedido(
            fechaRecojo: _fechaRecojo,
            horaRecojo: _horaRecojo,
            horaCtrl: _horaCtrl,
            onFechaChanged: (f) => setState(() => _fechaRecojo = f),
            onHoraChanged: (h) => setState(() => _horaRecojo = h),
          ),
          const SizedBox(height: 24),
          _BotonCrearPedido(isCreating: _isCreating, onPressed: _crearPedido),
        ],
      ),
    );
  }
}

class _DatosFormularioPedido {
  final String nombre;
  final double total;
  final double pagado;

  const _DatosFormularioPedido({
    required this.nombre,
    required this.total,
    required this.pagado,
  });
}

class _BotonCrearPedido extends StatelessWidget {
  final bool isCreating;
  final VoidCallback onPressed;

  const _BotonCrearPedido({
    required this.isCreating,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton.icon(
        onPressed: isCreating ? null : onPressed,
        icon: isCreating
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.onPrimary,
                ),
              )
            : const Icon(Icons.add),
        label: Text(isCreating ? 'Creando...' : 'Crear Pedido'),
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(double.infinity, 48),
        ),
      ),
    );
  }
}
