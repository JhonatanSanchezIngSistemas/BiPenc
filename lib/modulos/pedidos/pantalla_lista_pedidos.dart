import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/servicios/servicio_pedidos.dart';
import 'componentes/filtros_pedidos.dart';
import 'componentes/tarjeta_pedido.dart';
import 'componentes/modal_crear_pedido.dart';
import 'componentes/modal_detalle_pedido.dart';

class PantallaListaPedidos extends StatefulWidget {
  const PantallaListaPedidos({super.key});

  @override
  State<PantallaListaPedidos> createState() => _PantallaListaPedidosState();
}

class _PantallaListaPedidosState extends State<PantallaListaPedidos> {
  final _service = ServicioPedidos();
  late Future<List<Pedido>> _futureOrders;
  FiltroPedidos _filter = FiltroPedidos.todos;

  @override
  void initState() {
    super.initState();
    _futureOrders = _service.getPedidos();
  }

  Future<void> _refrescar() async {
    setState(() {
      _futureOrders = _service.getPedidos();
    });
  }

  List<Pedido> _ordenarYFiltrar(List<Pedido> source) {
    final filtered = source.where((o) {
      switch (_filter) {
        case FiltroPedidos.porCobrar:
          return !o.estaCancelado;
        case FiltroPedidos.canceladas:
          return o.estaCancelado;
        case FiltroPedidos.todos:
          return true;
      }
    }).toList();

    filtered.sort((a, b) {
      final byPriority = a.prioridadAtencion.compareTo(b.prioridadAtencion);
      if (byPriority != 0) return byPriority;
      return a.llegadaAt.compareTo(b.llegadaAt);
    });
    return filtered;
  }

  Future<void> _depurarExpirados() async {
    final cant = await _service.limpiarPedidosExpirados();
    if (!mounted) return;
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(cant > 0
            ? '$cant pedido(s) web expirado(s) cancelados automáticamente'
            : 'No hay pedidos web expirados pendientes'),
        backgroundColor: scheme.primary,
      ),
    );
    _refrescar();
  }

  void _mostrarCrearPedido() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => ModalCrearPedido(
        onCreated: () {
          _refrescar();
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _mostrarDetallesPedido(Pedido orden) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => ModalDetallesPedido(
        orden: orden,
        onActualizar: () {
          _refrescar();
          Navigator.pop(ctx);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text('Listas de Pedidos',
            style: TextStyle(color: scheme.onSurface)),
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.timer_off_outlined),
            tooltip: 'Depurar pedidos web expirados (>2h)',
            onPressed: _depurarExpirados,
          ),
        ],
      ),
      body: FutureBuilder<List<Pedido>>(
        future: _futureOrders,
        builder: (ctx, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: scheme.primary),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64, color: scheme.error),
                  const SizedBox(height: 16),
                  Text(
                    'Error al cargar pedidos: ${snapshot.error}',
                    style: TextStyle(color: scheme.onSurface),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _refrescar,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ],
              ),
            );
          }

          final ordenes = _ordenarYFiltrar(snapshot.data ?? []);
          final totalPendiente =
              ordenes.fold<double>(0, (s, o) => s + o.saldoPendiente);
          final canceladas = ordenes.where((o) => o.estaCancelado).length;

          if (ordenes.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refrescar,
              backgroundColor: scheme.surface,
              color: scheme.primary,
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inbox_outlined,
                              size: 80,
                              color: scheme.onSurfaceVariant
                                  .withValues(alpha: 0.6)),
                          const SizedBox(height: 24),
                          Text(
                            'No hay listas de pedidos',
                            style: TextStyle(
                                color: scheme.onSurfaceVariant, fontSize: 18),
                          ),
                          const SizedBox(height: 32),
                          FilledButton.icon(
                            onPressed: _mostrarCrearPedido,
                            icon: const Icon(Icons.add, size: 24),
                            label: const Text('Crear Primer Pedido'),
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.primary,
                              foregroundColor: scheme.onPrimary,
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refrescar,
            backgroundColor: scheme.surface,
            color: scheme.primary,
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                EncabezadoResumenPedidos(
                  total: ordenes.length,
                  canceladas: canceladas,
                  pendiente: totalPendiente,
                  current: _filter,
                  onFilterChange: (f) => setState(() => _filter = f),
                ),
                const SizedBox(height: 8),
                ...ordenes.map((o) => TarjetaPedido(
                      orden: o,
                      onTap: () => _mostrarDetallesPedido(o),
                    )),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _mostrarCrearPedido,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo Pedido'),
      ),
    );
  }
}
