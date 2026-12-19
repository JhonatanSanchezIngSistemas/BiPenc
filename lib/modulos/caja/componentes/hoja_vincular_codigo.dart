import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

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

  Future<void> _confirmarVinculo() async {
    final target = _seleccionado;
    if (target == null) return;

    // Check duplicado: ¿ya hay un vínculo para este código?
    final vinculosExistentes =
        await _checkVinculosExistentes(widget.codigoBarras);
    if (vinculosExistentes.isNotEmpty && !_esModoCorreccion) {
      if (!mounted) return;
      final confirmar = await _mostrarAlertaDuplicado(context, vinculosExistentes);
      if (confirmar != true) return;
    }

    if (!mounted) return;
    setState(() => _vinculando = true);

    try {
      if (_esModoCorreccion) {
        await widget.pos.corregirVinculo(
          widget.codigoBarras,
          widget.productoAntiguo!,
          target,
        );
      } else {
        await widget.pos.vincularCodigo(widget.codigoBarras, target);
      }

      HapticFeedback.heavyImpact();

      if (!mounted) return;
      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(children: [
            const Icon(Icons.link, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _esModoCorreccion
                    ? 'Vínculo corregido: "${target.nombre}"'
                    : '"${widget.codigoBarras}" vinculado a "${target.nombre}"',
              ),
            ),
          ]),
          backgroundColor: TokensColor.exito,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e, st) {
      RegistroApp.error(
        'Error vinculando código de barras ${widget.codigoBarras}',
        tag: 'BARCODE',
        error: e,
        stackTrace: st,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error al vincular: $e'),
          backgroundColor: TokensColor.error,
        ));
      }
    } finally {
      if (mounted) setState(() => _vinculando = false);
    }
  }

  Future<List<Map<String, dynamic>>> _checkVinculosExistentes(
      String codigo) async {
    try {
      return await ServicioDbLocal.getVinculosPorCodigo(codigo);
    } catch (e, st) {
      RegistroApp.warn(
        'Error consultando vínculos locales por código',
        tag: 'BARCODE',
        error: e,
        stackTrace: st,
      );
      return [];
    }
  }

  Future<bool?> _mostrarAlertaDuplicado(
      BuildContext ctx, List<Map<String, dynamic>> existentes) {
    return showDialog<bool>(
      context: ctx,
      builder: (dCtx) {
        final cs = Theme.of(dCtx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: TokensColor.advertencia),
              const SizedBox(width: 8),
              Text(
                'Código ya vinculado',
                style: TextStyle(color: cs.onSurface, fontSize: 16),
              ),
            ],
          ),
          content: Text(
            'Este código ya está vinculado a ${existentes.length} producto(s).\n\n'
            '¿Estás seguro de que también pertenece al producto seleccionado?',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(
                'Cancelar',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: TokensColor.advertencia,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
              ),
              onPressed: () => Navigator.pop(dCtx, true),
              child: const Text('Vincular igual'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isModoCorreccion = _esModoCorreccion;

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
            // Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isModoCorreccion ? Icons.edit_attributes : Icons.add_link,
                    color: cs.onPrimaryContainer,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isModoCorreccion
                            ? 'Corregir Vínculo'
                            : 'Vincular Código',
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Código: "${widget.codigoBarras}"',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (isModoCorreccion) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cs.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.link_off, color: cs.error, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Se desvinculará de: "${widget.productoAntiguo!.nombre}"',
                        style: TextStyle(
                          color: cs.onErrorContainer,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Buscador
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              style: TextStyle(color: cs.onSurface),
              onChanged: _onSearch,
              decoration: InputDecoration(
                hintText: 'Buscar producto por nombre, marca o SKU...',
                hintStyle: TextStyle(color: cs.onSurfaceVariant),
                prefixIcon: Icon(Icons.search, color: cs.primary, size: 20),
                suffixIcon: _buscando
                    ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.primary,
                          ),
                        ),
                      )
                    : null,
                filled: true,
                fillColor: cs.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: cs.outline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: cs.outline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: cs.primary, width: 1.5),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Resultados de búsqueda
            if (_resultados.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.35,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _resultados.length,
                  itemBuilder: (_, i) {
                    final p = _resultados[i];
                    final isSelected = _seleccionado?.id == p.id;
                    return _ResultadoItem(
                      producto: p,
                      isSelected: isSelected,
                      onTap: () => setState(() => _seleccionado = p),
                    );
                  },
                ),
              )
            else if (!_buscando && _searchCtrl.text.length >= 2)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Sin resultados',
                  style: TextStyle(color: cs.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ),

            const SizedBox(height: 16),

            // Botón de confirmación
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor:
                    _seleccionado != null ? cs.primary : cs.surfaceContainerHighest,
                foregroundColor:
                    _seleccionado != null ? cs.onPrimary : cs.onSurfaceVariant,
                disabledBackgroundColor: cs.surfaceContainerHighest,
                disabledForegroundColor: cs.onSurfaceVariant,
                minimumSize: const Size(double.infinity, 48),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: (_seleccionado != null && !_vinculando)
                  ? _confirmarVinculo
                  : null,
              icon: _vinculando
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.onPrimary,
                      ),
                    )
                  : Icon(isModoCorreccion ? Icons.swap_horiz : Icons.link),
              label: Text(
                _seleccionado != null
                    ? (isModoCorreccion
                        ? 'Corregir a "${_seleccionado!.nombre}"'
                        : 'Vincular a "${_seleccionado!.nombre}"')
                    : 'Selecciona un producto primero',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultadoItem extends StatelessWidget {
  final Producto producto;
  final bool isSelected;
  final VoidCallback onTap;

  const _ResultadoItem({
    required this.producto,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? cs.primaryContainer
                : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? cs.primary : cs.outline,
            ),
          ),
          child: Row(
            children: [
              if (isSelected)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: cs.primary,
                    size: 18,
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      producto.nombre,
                      style: TextStyle(
                        color: isSelected
                            ? cs.onPrimaryContainer
                            : cs.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (producto.marca.isNotEmpty)
                      Text(
                        producto.marca,
                        style: TextStyle(
                          color: isSelected
                              ? cs.onPrimaryContainer.withValues(alpha: 0.8)
                              : cs.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                producto.precioBase > 0
                    ? 'S/.${producto.precioBase.toStringAsFixed(2)}'
                    : '',
                style: TextStyle(
                  color: cs.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

