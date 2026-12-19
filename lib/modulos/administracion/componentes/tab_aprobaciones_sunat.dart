import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../datos/modelos/venta.dart';
import '../../../servicios/sunat/servicio_sunat.dart';
import '../../../utilidades/registro_app.dart';

/// Pestaña exclusiva de Administrador para aprobar o rechazar
/// comprobantes (Facturas y Boletas) pendientes de emisión a SUNAT.
class TabAprobacionesSunat extends StatefulWidget {
  /// Callback opcional que notifica la cantidad de solicitudes pendientes.
  final ValueChanged<int>? onCountChanged;

  /// Crea la pestaña de aprobaciones SUNAT.
  const TabAprobacionesSunat({super.key, this.onCountChanged});

  @override
  State<TabAprobacionesSunat> createState() => _TabAprobacionesSunatState();
}

class _TabAprobacionesSunatState extends State<TabAprobacionesSunat> {
  static const _cols = 'id, correlativo, tipo_comprobante_cod, sunat_tipo_cod, '
      'documento_cliente, nombre_cliente, total, subtotal, igv, metodo_pago, '
      'alias_vendedor, items, created_at, estado_sunat, anulado';

  List<Map<String, dynamic>> _pendientes = [];
  bool _cargando = true;
  String? _procesandoId;

  @override
  void initState() {
    super.initState();
    _cargarPendientes();
  }

  Future<void> _cargarPendientes() async {
    if (mounted) setState(() => _cargando = true);
    try {
      final res = await Supabase.instance.client
          .from('ventas')
          .select(_cols)
          .eq('estado_sunat', 'pendiente_aprobacion')
          .eq('anulado', false)
          .order('created_at', ascending: false)
          .limit(50);
      final lista = (res as List).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _pendientes = lista;
        _cargando = false;
      });
      widget.onCountChanged?.call(lista.length);
    } catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);
      _mostrarSnack('Error al cargar pendientes: $e', esError: true);
    }
  }

  Future<void> _aprobarYEmitir(Map<String, dynamic> row) async {
    final id = row['id']?.toString() ?? '';
    if (id.isEmpty || _procesandoId != null) return;
    setState(() => _procesandoId = id);
    try {
      final venta = Venta.fromMap(row);
      final res = await ServicioSunat().emitirComprobanteRemoto(
        venta: venta,
        ventaIdSupabase: id,
      );
      if (!mounted) return;
      await _mostrarResultadoEmision(venta.correlativo ?? id, res);
      await _cargarPendientes();
    } catch (e) {
      if (mounted) _mostrarSnack('Error al emitir: $e', esError: true);
    } finally {
      if (mounted) setState(() => _procesandoId = null);
    }
  }

  Future<void> _rechazarSolicitud(Map<String, dynamic> row) async {
    final id = row['id']?.toString() ?? '';
    final corr = (row['correlativo'] ?? id).toString();
    if (id.isEmpty || _procesandoId != null) return;
    if (!await _confirmarRechazo(corr)) return;
    setState(() => _procesandoId = id);
    try {
      await Supabase.instance.client.from('ventas').update({
        'anulado': true,
        'estado': 'ANULADO',
        'estado_sunat': 'ANULADO',
        'anulado_motivo': 'Rechazado por Admin antes de emitir a SUNAT',
      }).eq('id', row['id']);
      if (!mounted) return;
      _mostrarSnack('Solicitud $corr rechazada y anulada.');
      await _cargarPendientes();
    } catch (e) {
      if (mounted) _mostrarSnack('Error al rechazar: $e', esError: true);
    } finally {
      if (mounted) setState(() => _procesandoId = null);
    }
  }

  Future<bool> _confirmarRechazo(String corr) async {
    final cs = Theme.of(context).colorScheme;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar comprobante'),
        content: Text('¿Anular $corr sin emitir a SUNAT?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: cs.error), onPressed: () => Navigator.pop(ctx, true), child: const Text('Rechazar')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _mostrarResultadoEmision(String corr, ResultadoEmisionSunat? res) async {
    final ok = res != null && res.estadoSunat.toLowerCase() != 'rechazado';
    final hash = res?.sunatHash;
    final msg = ok
        ? 'Estado: ${res.estadoSunat.toUpperCase()}'
            '${hash != null && hash.isNotEmpty ? '\nHash: $hash' : ''}'
        : (res?.sunatDescription ?? 'No se pudo emitir el comprobante.');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ok ? 'Emitido: $corr' : 'Error SUNAT: $corr'),
        content: Text(msg),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Aceptar'))],
      ),
    );
  }

  void _mostrarSnack(String mensaje, {bool esError = false}) {
    final cs = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: esError ? cs.error : cs.primary),
    );
  }

  bool _esFactura(Map<String, dynamic> row) {
    final cod = (row['tipo_comprobante_cod'] ?? row['sunat_tipo_cod'] ?? '').toString().trim();
    final corr = (row['correlativo'] ?? '').toString().toUpperCase();
    return cod == '01' || corr.startsWith('F');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_cargando) return Center(child: CircularProgressIndicator(color: cs.primary));
    return RefreshIndicator(
      onRefresh: _cargarPendientes,
      child: _pendientes.isEmpty
          ? _buildEmptyState(cs)
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _pendientes.length,
              itemBuilder: (_, i) => _buildCard(_pendientes[i], cs),
            ),
    );
  }

  Widget _buildEmptyState(ColorScheme cs) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
          Icon(Icons.verified_outlined, size: 56, color: cs.outline),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text('No hay Facturas ni Boletas pendientes de aprobación',
                textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
          ),
        ],
      );

  Widget _buildCard(Map<String, dynamic> row, ColorScheme cs) {
    final id = row['id']?.toString() ?? '';
    final corr = (row['correlativo'] ?? id).toString();
    final total = (row['total'] as num?)?.toDouble() ?? 0.0;
    final cliente = (row['nombre_cliente'] ?? 'Cliente varios').toString();
    final doc = (row['documento_cliente'] ?? '—').toString();
    final vendedor = (row['alias_vendedor'] ?? 'Vendedor').toString();
    final fecha = DateTime.tryParse('${row['created_at'] ?? ''}')?.toLocal();
    final fechaTxt = fecha != null ? ' • ${DateFormat('dd/MM HH:mm').format(fecha)}' : '';
    return Card(
      color: cs.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: cs.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(corr, _esFactura(row), total, cs),
            const SizedBox(height: 8),
            Text('$cliente • Doc: $doc', style: TextStyle(color: cs.onSurface, fontSize: 13)),
            Text('Vendedor: $vendedor$fechaTxt', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
            const SizedBox(height: 8),
            _buildItemsResumen(row['items'], cs),
            const SizedBox(height: 12),
            _buildActions(row, _procesandoId == id, cs),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String corr, bool esFactura, double total, ColorScheme cs) {
    final badgeColor = esFactura ? cs.tertiary : cs.primary;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: badgeColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
          child: Text(esFactura ? 'FACTURA' : 'BOLETA', style: TextStyle(color: badgeColor, fontWeight: FontWeight.bold, fontSize: 11)),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(corr, style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.bold, fontSize: 15))),
        Text('S/ ${total.toStringAsFixed(2)}', style: TextStyle(color: cs.primary, fontWeight: FontWeight.bold, fontSize: 16)),
      ],
    );
  }

  Widget _buildItemsResumen(dynamic rawItems, ColorScheme cs) {
    final items = rawItems is List ? rawItems.whereType<Map>().toList() : <Map>[];
    if (items.isEmpty) return Text('Sin detalle de ítems', style: TextStyle(color: cs.outline, fontSize: 12));
    final muestra = items.take(3).map((it) {
      final cant = (it['cantidad'] as num?)?.toInt() ?? 1;
      final nom = (it['nombre'] ?? it['producto_nombre'] ?? 'Producto').toString();
      return '${cant}x $nom';
    }).join(' • ');
    final extra = items.length > 3 ? ' (+${items.length - 3} más)' : '';
    return Text('$muestra$extra', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12));
  }

  Widget _buildActions(Map<String, dynamic> row, bool ocupado, ColorScheme cs) => Row(
        children: [
          OutlinedButton.icon(
            onPressed: ocupado
                ? null
                : () {
                    RegistroApp.info('Botón Rechazar SUNAT', tag: 'UX_ACCION');
                    _rechazarSolicitud(row);
                  },
            style: OutlinedButton.styleFrom(foregroundColor: cs.error, side: BorderSide(color: cs.error.withValues(alpha: 0.6))),
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Rechazar'),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: ocupado
                  ? null
                  : () {
                      RegistroApp.info(
                        'Botón Aprobar y Emitir SUNAT',
                        tag: 'UX_ACCION',
                      );
                      _aprobarYEmitir(row);
                    },
              icon: ocupado
                  ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: cs.onPrimary))
                  : const Icon(Icons.check_circle_outline, size: 18),
              label: Text(ocupado ? 'Emitiendo...' : 'Aprobar y Emitir SUNAT'),
            ),
          ),
        ],
      );
}
