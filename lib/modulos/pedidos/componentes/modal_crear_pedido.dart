import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:bipenc/servicios/servicio_pedidos.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

class ModalCrearPedido extends StatefulWidget {
  final VoidCallback onCreated;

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
  String? _destinatario; // NIÑO / NIÑA / null
  final _notasCtrl = TextEditingController();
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
    // Necesita contexto para Localizations/MaterialLocalizations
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

  InputDecoration _campoDecoracion(
    BuildContext context,
    String label,
    IconData icon, {
    Widget? suffixIcon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: scheme.outline),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      prefixIcon: Icon(icon, color: scheme.primary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: borde,
      enabledBorder: borde,
    );
  }

  Future<void> _crearPedido() async {
    if (_isCreating) return;
    final errorColor = Theme.of(context).colorScheme.error;

    final nombre = _clienteCtrl.text.trim();
    if (nombre.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: const Text('Ingresa nombre del cliente'),
            backgroundColor: errorColor),
      );
      return;
    }

    final total = double.tryParse(_totalCtrl.text.replaceAll(',', '.')) ?? 0;
    final pagado = double.tryParse(_pagadoCtrl.text.replaceAll(',', '.')) ?? 0;

    if (total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: const Text('Ingresa total válido (S/.)'),
            backgroundColor: errorColor),
      );
      return;
    }
    if (pagado < 0 || pagado > total) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: const Text('El pagado debe estar entre 0 y el total'),
            backgroundColor: errorColor),
      );
      return;
    }

    setState(() => _isCreating = true);

    try {
      final fechaHoraRecojo = DateTime(
        _fechaRecojo.year,
        _fechaRecojo.month,
        _fechaRecojo.day,
        _horaRecojo.hour,
        _horaRecojo.minute,
      );
      final created = await _service.createPedido(
        clienteNombre: nombre,
        montoAdelantado: pagado,
        totalLista: total,
        telefono: _telefonoCtrl.text.trim(),
        responsable: _responsablesSeleccionados.join(', '),
        bultos: int.tryParse(_bultosCtrl.text.trim()),
        destinatario: _destinatario,
        fechaRecojo: fechaHoraRecojo,
        notas: _notasCtrl.text.trim().isEmpty ? null : _notasCtrl.text.trim(),
      );

      if (created == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: const Text('No se pudo crear el pedido'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ));
        }
        return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pedido creado'),
            backgroundColor: TokensColor.exito,
          ),
        );
        widget.onCreated();

        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('¿Registrar productos ahora?'),
            content: const Text(
                'Puedes abrir el POS con la foto de la lista como referencia y escanear directamente.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Después')),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  GoRouter.of(context).go('/pos', extra: {
                    'orderId': created.id,
                    'fotoUrl': created.fotosUrls.isNotEmpty
                        ? created.fotosUrls.first
                        : null,
                  });
                },
                child: const Text('Ir al POS'),
              )
            ],
          ),
        );
      }
    } catch (e, st) {
      RegistroApp.error(
        'Error creando pedido',
        tag: 'PEDIDOS',
        error: e,
        stackTrace: st,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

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
          Text(
            'Crear Lista de Pedidos',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),

          // Cliente
          TextField(
            controller: _clienteCtrl,
            style: TextStyle(color: scheme.onSurface),
            decoration:
                _campoDecoracion(context, 'Nombre del Cliente', Icons.person),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _destinatario,
            decoration: _campoDecoracion(
                context, 'Destinatario', Icons.child_friendly),
            dropdownColor: scheme.surface,
            style: TextStyle(color: scheme.onSurface),
            items: const [
              DropdownMenuItem(value: 'NIÑO', child: Text('Niño')),
              DropdownMenuItem(value: 'NIÑA', child: Text('Niña')),
            ],
            onChanged: (v) => setState(() => _destinatario = v),
          ),
          const SizedBox(height: 16),

          // Responsables
          InputDecorator(
            decoration: _campoDecoracion(
                context, 'Responsables', Icons.badge_outlined),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _responsablesSeleccionados.isEmpty
                      ? [
                          Text('Sin asignar',
                              style: TextStyle(color: scheme.onSurfaceVariant))
                        ]
                      : _responsablesSeleccionados
                          .map((r) => Chip(
                                label: Text(r),
                                onDeleted: () => setState(
                                    () => _responsablesSeleccionados.remove(r)),
                              ))
                          .toList(),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _seleccionarResponsables,
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('Asignar responsables'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _telefonoCtrl,
            style: TextStyle(color: scheme.onSurface),
            keyboardType: TextInputType.phone,
            decoration: _campoDecoracion(
                context, 'Teléfono (opcional)', Icons.phone),
          ),
          const SizedBox(height: 16),

          // Total y pago
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _totalCtrl,
                  style: TextStyle(color: scheme.onSurface),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _campoDecoracion(
                      context, 'Total (S/.)', Icons.receipt_long),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _pagadoCtrl,
                  style: TextStyle(color: scheme.onSurface),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _campoDecoracion(
                      context, 'Pagado (S/.)', Icons.attach_money),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bultosCtrl,
            style: TextStyle(color: scheme.onSurface),
            keyboardType: TextInputType.number,
            decoration: _campoDecoracion(
                context, 'Bultos (opcional)', Icons.inventory_2_outlined),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _notasCtrl,
            style: TextStyle(color: scheme.onSurface),
            maxLines: 2,
            decoration:
                _campoDecoracion(context, 'Notas', Icons.note_alt_outlined),
          ),
          const SizedBox(height: 16),

          // Fecha/Hora Recojo
          InkWell(
            onTap: () async {
              FocusScope.of(context).unfocus();
              final picked = await showDatePicker(
                context: context,
                initialDate: _fechaRecojo,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) {
                setState(() => _fechaRecojo = picked);
              }
            },
            child: InputDecorator(
              decoration: _campoDecoracion(
                  context, 'Fecha de Recojo', Icons.calendar_today),
              child: Text(
                DateFormat('dd/MM/yyyy').format(_fechaRecojo),
                style: TextStyle(color: scheme.onSurface, fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _horaCtrl,
            style: TextStyle(color: scheme.onSurface),
            keyboardType: TextInputType.number,
            decoration: _campoDecoracion(
              context,
              'Hora de Recojo (HH:mm)',
              Icons.schedule,
              suffixIcon: IconButton(
                icon: Icon(Icons.access_time, color: scheme.onSurfaceVariant),
                onPressed: () async {
                  FocusScope.of(context).unfocus();
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _horaRecojo,
                  );
                  if (picked != null) {
                    setState(() {
                      _horaRecojo = picked;
                      _horaCtrl.text = picked.format(context);
                    });
                  }
                },
              ),
            ),
            onChanged: (v) {
              final parts = v.split(':');
              if (parts.length == 2) {
                final h = int.tryParse(parts[0]);
                final m = int.tryParse(parts[1]);
                if (h != null &&
                    m != null &&
                    h >= 0 &&
                    h < 24 &&
                    m >= 0 &&
                    m < 60) {
                  setState(() => _horaRecojo = TimeOfDay(hour: h, minute: m));
                }
              }
            },
          ),
          const SizedBox(height: 24),

          // Botón Crear
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: _isCreating ? null : _crearPedido,
              icon: _isCreating
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.add),
              label: Text(_isCreating ? 'Creando...' : 'Crear Pedido'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
                minimumSize: const Size(double.infinity, 48),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _seleccionarResponsables() async {
    final temp = Set<String>.from(_responsablesSeleccionados);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          final scheme = Theme.of(context).colorScheme;
          return AlertDialog(
            backgroundColor: scheme.surface,
            title: Text('Asignar responsables',
                style: TextStyle(color: scheme.onSurface)),
            content: SizedBox(
              width: 340,
              child: _responsablesDisponibles.isEmpty
                  ? Text('No se encontraron usuarios registrados',
                      style: TextStyle(color: scheme.onSurfaceVariant))
                  : ListView(
                      shrinkWrap: true,
                      children: _responsablesDisponibles
                          .map((u) => CheckboxListTile(
                                value: temp.contains(u),
                                onChanged: (v) {
                                  setStateDialog(() {
                                    if (v == true) {
                                      temp.add(u);
                                    } else {
                                      temp.remove(u);
                                    }
                                  });
                                },
                                title: Text(u,
                                    style: TextStyle(color: scheme.onSurface)),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                              ))
                          .toList(),
                    ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar')),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _responsablesSeleccionados
                      ..clear()
                      ..addAll(temp);
                  });
                  Navigator.pop(ctx);
                },
                child: const Text('Aplicar'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Modal Detalles Pedido ──────────────────────────────────────────────────
