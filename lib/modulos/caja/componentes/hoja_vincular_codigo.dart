import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/utilidades/registro_app.dart';

import 'vincular_codigo/buscador_resultados_vinculo.dart';
import 'vincular_codigo/dialogos_vincular_codigo.dart';
import 'vincular_codigo/encabezado_vincular_codigo.dart';

/// Hoja de vinculación "on-the-fly".
/// Se abre cuando:
///   a) Un código desconocido se escanea → permite vincularlo a un producto existente.
///   b) Un ítem del carrito necesita corrección de vínculo.
///
/// [codigoBarras] — código a vincular.
/// [productoAntiguo] — si se está corrigiendo, el producto actual del ítem.
///
/// Uso:
/// ```dart
/// await showHojaVincularCodigo(context, pos: pos, codigoBarras: '000000');
/// ```
Future<void> showHojaVincularCodigo(
  BuildContext context, {
  required ProveedorCaja pos,
  required String codigoBarras,
  Producto? productoAntiguo,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => HojaVincularCodigo(
      pos: pos,
      codigoBarras: codigoBarras,
      productoAntiguo: productoAntiguo,
    ),
  );
}

/// Hoja inferior para asociar o corregir el vínculo de un código de barras.
class HojaVincularCodigo extends StatefulWidget {
  final ProveedorCaja pos;
  final String codigoBarras;
  final Producto? productoAntiguo; // null = vincular nuevo, no-null = corregir

  const HojaVincularCodigo({
    super.key,
    required this.pos,
    required this.codigoBarras,
    this.productoAntiguo,
  });

  @override
  State<HojaVincularCodigo> createState() => _HojaVincularCodigoState();
}

class _HojaVincularCodigoState extends State<HojaVincularCodigo> {
  final _searchCtrl = TextEditingController();
  List<Producto> _resultados = [];
  Producto? _seleccionado;
  bool _buscando = false;
  bool _vinculando = false;
  Timer? _debounce;

  bool get _esModoCorreccion => widget.productoAntiguo != null;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearch(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _buscar(q));
  }

  Future<void> _buscar(String q) async {
    if (q.trim().length < 2) {
      if (mounted) setState(() => _resultados = []);
      return;
    }
    if (mounted) setState(() => _buscando = true);
    final res = await widget.pos.buscarProductos(q);
    if (mounted) {
      setState(() {
        _resultados = res;
        _buscando = false;
      });
    }
  }

  Future<bool> _validarDuplicadoSiAplica() async {
    if (_esModoCorreccion) return true;
    final existentes = await DialogosVincularCodigo.consultarVinculosExistentes(
      widget.codigoBarras,
    );
    if (existentes.isEmpty) return true;
    if (!mounted) return false;
    final confirmar = await DialogosVincularCodigo.mostrarAlertaDuplicado(
      context,
      existentes,
    );
    return confirmar == true;
  }

  Future<void> _ejecutarVinculo(Producto target) async {
    if (_esModoCorreccion) {
      await widget.pos.corregirVinculo(
        widget.codigoBarras,
        widget.productoAntiguo!,
        target,
      );
      return;
    }
    await widget.pos.vincularCodigo(widget.codigoBarras, target);
  }

  Future<void> _confirmarVinculo() async {
    final target = _seleccionado;
    if (target == null) return;
    if (!await _validarDuplicadoSiAplica() || !mounted) return;

    setState(() => _vinculando = true);
    try {
      await _ejecutarVinculo(target);
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      Navigator.of(context).pop();
      DialogosVincularCodigo.mostrarExitoVinculo(
        context,
        esModoCorreccion: _esModoCorreccion,
        codigoBarras: widget.codigoBarras,
        nombreProducto: target.nombre,
      );
    } catch (e, st) {
      RegistroApp.error(
        'Error vinculando código de barras ${widget.codigoBarras}',
        tag: 'BARCODE',
        error: e,
        stackTrace: st,
      );
      if (mounted) DialogosVincularCodigo.mostrarErrorVinculo(context, e);
    } finally {
      if (mounted) setState(() => _vinculando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EncabezadoVincularCodigo(
              codigoBarras: widget.codigoBarras,
              esModoCorreccion: _esModoCorreccion,
              productoAntiguo: widget.productoAntiguo,
            ),
            const SizedBox(height: 16),
            BuscadorResultadosVinculo(
              controller: _searchCtrl,
              buscando: _buscando,
              onChanged: _onSearch,
              resultados: _resultados,
              seleccionado: _seleccionado,
              onSeleccionar: (producto) =>
                  setState(() => _seleccionado = producto),
            ),
            const SizedBox(height: 16),
            _BotonConfirmarVinculo(
              seleccionado: _seleccionado,
              vinculando: _vinculando,
              esModoCorreccion: _esModoCorreccion,
              onPressed: _confirmarVinculo,
            ),
          ],
        ),
      ),
    );
  }
}

class _BotonConfirmarVinculo extends StatelessWidget {
  final Producto? seleccionado;
  final bool vinculando;
  final bool esModoCorreccion;
  final VoidCallback onPressed;

  const _BotonConfirmarVinculo({
    required this.seleccionado,
    required this.vinculando,
    required this.esModoCorreccion,
    required this.onPressed,
  });

  String get _etiqueta {
    if (seleccionado == null) return 'Selecciona un producto primero';
    final nombre = seleccionado!.nombre;
    return esModoCorreccion ? 'Corregir a "$nombre"' : 'Vincular a "$nombre"';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final habilitado = seleccionado != null;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: habilitado ? cs.primary : cs.surfaceContainerHighest,
        foregroundColor: habilitado ? cs.onPrimary : cs.onSurfaceVariant,
        disabledBackgroundColor: cs.surfaceContainerHighest,
        disabledForegroundColor: cs.onSurfaceVariant,
        minimumSize: const Size(double.infinity, 48),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: (habilitado && !vinculando) ? onPressed : null,
      icon: vinculando
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: cs.onPrimary,
              ),
            )
          : Icon(esModoCorreccion ? Icons.swap_horiz : Icons.link),
      label: Text(_etiqueta),
    );
  }
}
