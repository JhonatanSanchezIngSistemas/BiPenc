import 'package:flutter/material.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/modales/modal_escaner.dart';

/// Abre la hoja modal de consulta rápida de precio por código o nombre.
Future<void> showHojaConsultaRapida(
  BuildContext context, {
  required ProveedorCaja pos,
}) async {
  final cs = Theme.of(context).colorScheme;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: cs.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _HojaConsultaRapida(pos: pos),
  );
}

class _HojaConsultaRapida extends StatefulWidget {
  final ProveedorCaja pos;

  const _HojaConsultaRapida({required this.pos});

  @override
  State<_HojaConsultaRapida> createState() => _HojaConsultaRapidaState();
}

class _HojaConsultaRapidaState extends State<_HojaConsultaRapida> {
  final _buscadorCtrl = TextEditingController();
  Producto? _producto;

  @override
  void dispose() {
    _buscadorCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch(String query) async {
    final res = await widget.pos.buscarProducto(query);
    if (mounted) setState(() => _producto = res);
  }

  Future<void> _escanear() async {
    final code = await openScanner(context, title: 'Consulta rápida');
    if (code == null || !mounted) return;
    _buscadorCtrl.text = code;
    await _fetch(code);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHandle(cs),
          const SizedBox(height: 12),
          _buildBuscador(cs),
          const SizedBox(height: 12),
          _buildResultado(cs),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildHandle(ColorScheme cs) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: cs.outline,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  Widget _buildBuscador(ColorScheme cs) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _buscadorCtrl,
            style: TextStyle(color: cs.onSurface),
            decoration: _inputDecoration(cs),
            onSubmitted: _fetch,
          ),
        ),
        IconButton(
          icon: Icon(Icons.qr_code_scanner, color: cs.primary),
          onPressed: _escanear,
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(ColorScheme cs) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: cs.outline),
    );
    return InputDecoration(
      hintText: 'Buscar por código o nombre',
      hintStyle: TextStyle(color: cs.onSurfaceVariant),
      prefixIcon: Icon(Icons.search, color: cs.primary),
      filled: true,
      fillColor: cs.surfaceContainerHighest,
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
    );
  }

  Widget _buildResultado(ColorScheme cs) {
    final producto = _producto;
    if (producto == null) {
      return Text(
        'Busca o escanea para ver precio rápido',
        style: TextStyle(color: cs.onSurfaceVariant),
      );
    }
    final presentacion = producto.presentaciones.isNotEmpty
        ? producto.presentaciones.first.name
        : 'Unidad';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            producto.nombre,
            style: TextStyle(
              color: cs.onSurface,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            presentacion,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            'Precio: S/.${producto.precioBase.toStringAsFixed(2)}',
            style: TextStyle(
              color: cs.primary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
