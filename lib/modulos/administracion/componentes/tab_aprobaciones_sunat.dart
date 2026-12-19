import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../datos/modelos/venta.dart';
import '../../../servicios/sunat/servicio_sunat.dart';
import '../../../ui/diseno/tokens.dart';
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
  Map<String, List<Map<String, dynamic>>> _itemsPorVenta = {};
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
      final ids = lista
          .map((r) => r['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      final itemsPorVenta = await _cargarItemsEnLote(ids);
      if (!mounted) return;
      setState(() {
        _pendientes = lista;
        _itemsPorVenta = itemsPorVenta;
        _cargando = false;
      });
      widget.onCountChanged?.call(lista.length);
    } catch (e, st) {
      RegistroApp.error(
        'Error cargando aprobaciones SUNAT pendientes',
        tag: 'ADMIN_SUNAT',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      setState(() => _cargando = false);
      _mostrarSnack('Error al cargar pendientes: $e', esError: true);
    }
  }

  /// Carga los ítems reales desde `public.venta_items` en una sola consulta en lote.
  Future<Map<String, List<Map<String, dynamic>>>> _cargarItemsEnLote(
    List<String> ids,
  ) async {
    if (ids.isEmpty) return {};
    try {
      final res = await Supabase.instance.client
          .from('venta_items')
          .select(
            'venta_id, producto_nombre_snapshot, cantidad, precio_unitario, subtotal',
          )
          .inFilter('venta_id', ids)
          .limit(300);
      final mapa = <String, List<Map<String, dynamic>>>{};
      for (final raw in (res as List)) {
        if (raw is! Map) continue;
        final item = Map<String, dynamic>.from(raw);
        final ventaId = item['venta_id']?.toString() ?? '';
        if (ventaId.isEmpty) continue;
        mapa.putIfAbsent(ventaId, () => []).add(item);
      }
      return mapa;
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudieron cargar venta_items en lote',
        tag: 'ADMIN_SUNAT',
        error: e,
        stackTrace: st,
      );
      return {};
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
    } catch (e, st) {
      RegistroApp.error(
        'Error al aprobar y emitir comprobante $id',
        tag: 'ADMIN_SUNAT',
        error: e,
        stackTrace: st,
      );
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
    } catch (e, st) {
      RegistroApp.error(
        'Error al rechazar solicitud SUNAT $corr',
        tag: 'ADMIN_SUNAT',
        error: e,
        stackTrace: st,
      );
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? cs.outline : TokensColor.borde;
    final id = row['id']?.toString() ?? '';
    final corr = (row['correlativo'] ?? id).toString();
    final total = (row['total'] as num?)?.toDouble() ?? 0.0;
    final cliente = (row['nombre_cliente'] ?? 'Cliente varios').toString();
    final doc = (row['documento_cliente'] ?? '-').toString();
    final vendedor = (row['alias_vendedor'] ?? 'Vendedor').toString();
    final fecha = DateTime.tryParse('${row['created_at'] ?? ''}')?.toLocal();
    final fechaTxt =
        fecha != null ? ' • ${DateFormat('dd/MM HH:mm').format(fecha)}' : '';
    final itemsRow = row['items'];
    final itemsReales = (itemsRow is List && itemsRow.isNotEmpty)
        ? itemsRow
        : (_itemsPorVenta[id] ?? const []);
    return Card(
      elevation: 0,
      color: cs.surface,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(corr, _esFactura(row), total, cs),
            const SizedBox(height: 10),
            Divider(height: 1, thickness: 1, color: dividerColor),
            const SizedBox(height: 10),
            Text(
              '$cliente • Doc: $doc',
              style: TextStyle(color: cs.onSurface, fontSize: 13),
            ),
            const SizedBox(height: 2),
            Text(
              'Vendedor: $vendedor$fechaTxt',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 10),
            _buildItemsResumen(itemsReales, cs, dividerColor),
            const SizedBox(height: 12),
            Divider(height: 1, thickness: 1, color: dividerColor),
            const SizedBox(height: 8),
            _buildActions(row, _procesandoId == id, cs, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    String corr,
    bool esFactura,
    double total,
    ColorScheme cs,
  ) {
    final badgeColor = esFactura ? TokensColor.navyProfundo : cs.primary;
    final badgeBg = esFactura
        ? badgeColor.withValues(alpha: 0.10)
        : cs.primary.withValues(alpha: 0.10);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: badgeBg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: badgeColor.withValues(alpha: 0.28)),
          ),
          child: Text(
            esFactura ? 'FACTURA' : 'BOLETA',
            style: TextStyle(
              color: badgeColor,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              letterSpacing: 0.3,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            corr,
            style: TextStyle(
              color: cs.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Text(
          'S/ ${total.toStringAsFixed(2)}',
          style: TextStyle(
            color: cs.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 16,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildItemsResumen(
    dynamic rawItems,
    ColorScheme cs,
    Color dividerColor,
  ) {
    final items =
        rawItems is List ? rawItems.whereType<Map>().toList() : <Map>[];
    if (items.isEmpty) {
      return Text(
        'Sin detalle de ítems',
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
      );
    }
    final visibles = items.take(4).toList();
    final extra = items.length - visibles.length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final it in visibles) _buildItemLine(it, cs),
          if (extra > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Y $extra ítem(s) adicional(es)',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildItemLine(Map it, ColorScheme cs) {
    final cantRaw = it['cantidad'] as num?;
    final cantTxt = cantRaw == null
        ? '1'
        : (cantRaw % 1 == 0 ? '${cantRaw.toInt()}' : cantRaw.toString());
    final nom = (it['producto_nombre_snapshot'] ??
            it['nombre'] ??
            it['producto_nombre'] ??
            'Producto')
        .toString();
    final subNum = (it['subtotal'] as num?)?.toDouble();
    final precioNum = (it['precio_unitario'] as num?)?.toDouble();
    final monto = subNum ??
        (precioNum != null && cantRaw != null ? precioNum * cantRaw : null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(
            '${cantTxt}x ',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Expanded(
            child: Text(
              nom,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSurface, fontSize: 12),
            ),
          ),
          if (monto != null) ...[
            const SizedBox(width: 8),
            Text(
              'S/ ${monto.toStringAsFixed(2)}',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActions(
    Map<String, dynamic> row,
    bool ocupado,
    ColorScheme cs,
    bool isDark,
  ) {
    final primaryBg =
        isDark ? TokensColor.exitoSolidoOscuro : TokensColor.navyProfundo;
    return Row(
      children: [
        TextButton(
          onPressed: ocupado
              ? null
              : () {
                  RegistroApp.info('Botón Rechazar SUNAT', tag: 'UX_ACCION');
                  _rechazarSolicitud(row);
                },
          style: TextButton.styleFrom(
            foregroundColor: cs.error,
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          child: const Text('Rechazar'),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            onPressed: ocupado
                ? null
                : () {
                    RegistroApp.info(
                      'Botón Aprobar y Emitir SUNAT',
                      tag: 'UX_ACCION',
                    );
                    _aprobarYEmitir(row);
                  },
            style: FilledButton.styleFrom(
              backgroundColor: primaryBg,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: ocupado
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Aprobar y Emitir'),
          ),
        ),
      ],
    );
  }
}
