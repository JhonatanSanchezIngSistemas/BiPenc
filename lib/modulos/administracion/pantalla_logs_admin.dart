import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../servicios/supabase/servicio_auditoria.dart';
import '../../utilidades/registro_app.dart';

/// Visor centralizado de Logs y Auditoría para Administradores.
/// Muestra quién realizó cada acción, fecha/hora, dispositivo de origen y detalle.
class PantallaLogsAdmin extends StatefulWidget {
  const PantallaLogsAdmin({super.key});

  @override
  State<PantallaLogsAdmin> createState() => _PantallaLogsAdminState();
}

class _PantallaLogsAdminState extends State<PantallaLogsAdmin> {
  static const List<String> _modulos = [
    'TODOS',
    'VENTAS',
    'INVENTARIO',
    'CAJA',
    'PEDIDOS',
    'IMPRESION',
    'SISTEMA',
  ];

  final DateFormat _fmt = DateFormat('dd/MM/yyyy HH:mm:ss');
  List<Map<String, dynamic>> _logs = [];
  bool _cargando = true;
  String? _error;
  String _moduloActivo = 'TODOS';
  String _busqueda = '';
  bool _soloImportantes = true;

  static const _clavesImportantes = [
    'ANUL',
    'BAJA',
    'CIERRE',
    'REABRIR',
    'DELETE',
    'PRECIO',
    'STOCK',
    'CORRELATIV',
    'CONFIG',
    'PIN',
    'USUARIO',
    'ELIMINAR',
    'SIN_STOCK',
    'DESCUENTO',
    'ERROR',
  ];

  @override
  void initState() {
    super.initState();
    _cargarLogs();
  }

  Future<void> _cargarLogs() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final data = await ServicioAuditoriaSupabase.obtenerLogs(
        modulo: _moduloActivo,
        limit: 150,
      );
      if (!mounted) return;
      setState(() => _logs = data);
    } catch (e, st) {
      RegistroApp.error(
        'Error cargando logs de auditoría',
        tag: 'ADMIN',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      setState(() => _error = 'No se pudieron cargar los logs: $e');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _confirmarPurga() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Limpiar logs > 90 días'),
        content: const Text(
          'La limpieza automática corre cada domingo (retención de 3 meses). '
          '¿Deseas ejecutar la purga manual de registros mayores a 90 días ahora?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Purgar ahora'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    try {
      final res = await ServicioAuditoriaSupabase.purgarLogsAntiguos(dias: 90);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Purga completada: ${res['purgados_audit_logs'] ?? 0} registros eliminados.',
          ),
        ),
      );
      await _cargarLogs();
    } catch (e, st) {
      RegistroApp.error(
        'Error purgando logs antiguos',
        tag: 'ADMIN',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al purgar logs: $e')),
      );
    }
  }

  List<Map<String, dynamic>> get _logsFiltrados {
    final q = _busqueda.trim().toLowerCase();
    return _logs.where((row) {
      if (_soloImportantes && !_esEventoImportante(row)) return false;
      if (q.isEmpty) return true;
      final texto = [
        row['usuario_nombre'],
        row['rol'],
        row['origen'],
        row['modulo'],
        row['operacion'],
        row['tabla'],
        row['registro_id'],
      ].map((e) => (e ?? '').toString().toLowerCase()).join(' ');
      return texto.contains(q);
    }).toList();
  }

  bool _esEventoImportante(Map<String, dynamic> row) {
    final texto = [
      row['operacion'],
      row['tabla'],
      row['detalle'],
    ].map((e) => (e ?? '').toString().toUpperCase()).join(' ');
    return _clavesImportantes.any(texto.contains);
  }

  @override
  Widget build(BuildContext context) {
    final items = _logsFiltrados;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Logs y Auditoría'),
        actions: [
          IconButton(
            tooltip: _soloImportantes
                ? 'Mostrando solo importantes (toca para ver todos)'
                : 'Mostrando todos (toca para filtrar importantes)',
            icon: Icon(
              _soloImportantes ? Icons.filter_alt : Icons.filter_alt_outlined,
            ),
            onPressed: () =>
                setState(() => _soloImportantes = !_soloImportantes),
          ),
          IconButton(
            tooltip: 'Purgar logs > 90 días',
            icon: const Icon(Icons.cleaning_services_outlined),
            onPressed: _confirmarPurga,
          ),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargarLogs,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildCabeceraFiltros(context),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      )
                    : items.isEmpty
                        ? const Center(
                            child: Text('No hay registros para este filtro.'),
                          )
                        : RefreshIndicator(
                            onRefresh: _cargarLogs,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(12),
                              itemCount: items.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) => _buildTarjetaLog(items[i]),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildCabeceraFiltros(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(bottom: BorderSide(color: cs.outline.withValues(alpha: 0.35))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Buscar por usuario, módulo, tabla u origen...',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onChanged: (v) => setState(() => _busqueda = v),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _modulos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final mod = _modulos[i];
                final seleccionado = _moduloActivo == mod;
                return ChoiceChip(
                  label: Text(mod, style: const TextStyle(fontSize: 12)),
                  selected: seleccionado,
                  onSelected: (_) {
                    setState(() => _moduloActivo = mod);
                    _cargarLogs();
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Retención automática: 90 días (purga semanal domingos 03:00 UTC)',
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildTarjetaLog(Map<String, dynamic> row) {
    final fechaRaw = DateTime.tryParse((row['created_at'] ?? '').toString());
    final fechaStr =
        fechaRaw != null ? _fmt.format(fechaRaw.toLocal()) : 'Sin fecha';
    final modulo = (row['modulo'] ?? 'SISTEMA').toString();
    final operacion = (row['operacion'] ?? '').toString();
    final usuario = (row['usuario_nombre'] ?? 'Sistema').toString();
    final rol = (row['rol'] ?? '').toString();
    final origen = (row['origen'] ?? 'BiPenc').toString();
    final tabla = (row['tabla'] ?? '').toString();
    final regId = (row['registro_id'] ?? '').toString();
    final detalleJson = const JsonEncoder.withIndent('  ').convert(
      row['detalle'] ?? const {},
    );

    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: cs.outline.withValues(alpha: 0.35)),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '$modulo · $operacion',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$tabla${regId.isNotEmpty ? ' #$regId' : ''}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '$fechaStr · $usuario${rol.isNotEmpty ? ' ($rol)' : ''} · Desde: $origen',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
            child: SelectableText(
              detalleJson,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: cs.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
