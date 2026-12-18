import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'componentes/banner_alertas_inventario.dart';
import 'componentes/barra_filtros_inventario.dart';
import 'componentes/dialogo_etiquetas_inventario.dart';
import 'componentes/modal_procesar_borradores_ia.dart';
import 'componentes/sheet_detalle_producto.dart';
import 'componentes/tarjeta_producto_inventario.dart';
import 'controlador_inventario.dart';

/// Pantalla principal del catálogo de inventario con búsqueda, filtros dinámicos,
/// sincronización en tiempo real y acciones rápidas por rol.
class PantallaInventario extends StatefulWidget {
  const PantallaInventario({super.key});

  @override
  State<PantallaInventario> createState() => _PantallaInventarioState();
}

class _PantallaInventarioState extends State<PantallaInventario> {
  final ControladorInventario _ctrl = ControladorInventario();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScrollInventario);
    _cargarProductos();
    _sincronizar();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _onScrollInventario() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 320 && _ctrl.hayMas) {
      _ctrl.cargarMas();
    }
  }

  Future<void> _cargarProductos() async {
    final err = await _ctrl.cargarProductos();
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(err),
          backgroundColor: Theme.of(context).colorScheme.error));
    }
  }

  Future<void> _sincronizar() async {
    final err = await _ctrl.sincronizar();
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(err), backgroundColor: TokensColor.advertencia));
    }
  }

  void _abrirModalProcesamientoIa() {
    final borradores = _ctrl.borradoresConFoto;
    if (borradores.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (_) => ModalProcesarBorradoresIa(
        borradores: borradores,
        onCompletado: () {
          _cargarProductos();
          _sincronizar();
        },
      ),
    );
  }

  void _mostrarDetalleProducto(Producto producto) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SheetDetalleProducto(
        producto: producto,
        onEditar: () {
          Navigator.pop(ctx);
          _abrirEditor(producto);
        },
        onEliminar: () {
          Navigator.pop(ctx);
          _confirmarEliminar(producto);
        },
        onAgregarVenta: () {
          context.read<ProveedorCaja>().agregarProducto(producto);
          Navigator.pop(ctx);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${producto.nombre} agregado a Caja POS'),
              action: SnackBarAction(
                label: 'Ir a Caja',
                onPressed: () => context.go('/pos'),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _abrirEditor(Producto producto) async {
    final res = await context.push<bool>('/inventario/editar', extra: producto);
    if (res == true) _cargarProductos();
  }

  Future<void> _confirmarEliminar(Producto producto) async {
    final errorColor = Theme.of(context).colorScheme.error;
    if (!ServicioSesion().puedeGestionarProductos) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Solo un Administrador puede eliminar productos.'),
          backgroundColor: errorColor,
        ),
      );
      return;
    }
    final confirmado = await confirmarEliminarProductoDialog(context, producto);
    if (!confirmado || !mounted) return;
    final err = await _ctrl.eliminarProducto(producto);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      err == null
          ? SnackBar(content: Text('✅ "${producto.nombre}" eliminado'))
          : SnackBar(content: Text(err), backgroundColor: errorColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: BarraFiltrosInventario(
            searchController: _searchController,
            filtrosDinamicos: _ctrl.filtrosDinamicos,
            filtroActivo: _ctrl.filtroActivo,
            totalBorradoresConFoto: _ctrl.totalBorradoresConFoto,
            onSearchChanged: _ctrl.filtrarPorTexto,
            onSelectFiltro: _ctrl.seleccionarFiltro,
            onAbrirProcesamientoIa: _abrirModalProcesamientoIa,
            onImprimirEtiquetas: () =>
                ejecutarImpresionEtiquetas(context, _ctrl.productosFiltrados),
          ),
          body: StreamBuilder<List<Map<String, dynamic>>>(
            stream: ServicioBackend.streamProductos(),
            builder: (context, snapshot) => _buildBody(context, snapshot),
          ),
          floatingActionButton: ServicioSesion().puedeGestionarProductos
              ? FloatingActionButton.extended(
                  heroTag: 'fullAdd',
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  onPressed: () async {
                    final res = await context.push<bool>('/inventario/nuevo');
                    if (res == true) _cargarProductos();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Completo',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                )
              : null,
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncSnapshot<List<Map<String, dynamic>>> snapshot,
  ) {
    final scheme = Theme.of(context).colorScheme;
    if (snapshot.hasError && _ctrl.productosFiltrados.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off,
                  color: TokensColor.advertencia, size: 42),
              const SizedBox(height: 10),
              Text('Sin internet. Mostrando datos locales.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    if (snapshot.connectionState == ConnectionState.waiting &&
        _ctrl.productosBase.isEmpty) {
      return Center(
          child: CircularProgressIndicator(color: scheme.primary));
    }

    if (snapshot.hasData) _ctrl.aplicarStreamRemoto(snapshot.data!);

    if (_ctrl.productosFiltrados.isEmpty) {
      return _searchController.text.isEmpty
          ? const EstadoVacioInventario()
          : Center(
              child: Text('No se encontraron coincidencias',
                  style: TextStyle(color: scheme.onSurfaceVariant)));
    }

    return Column(
      children: [
        if (_ctrl.totalBorradoresConFoto > 0)
          BannerBorradoresIa(
            totalBorradores: _ctrl.totalBorradoresConFoto,
            onProcesar: _abrirModalProcesamientoIa,
          ),
        if (snapshot.hasError) const BannerModoOfflineInventario(),
        Expanded(child: _buildGridProductos(context)),
      ],
    );
  }

  Widget _buildGridProductos(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _sincronizar,
      color: scheme.primary,
      backgroundColor: scheme.surface,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final w = constraints.maxWidth;
          final cols =
              w < 540 ? 2 : (w < 840 ? 3 : (w / 210).floor().clamp(4, 6));
          final ratio = w < 540 ? 0.72 : (w < 840 ? 0.78 : 0.82);
          final visibles = _ctrl.visibles;
          final hayMas = _ctrl.hayMas;
          return GridView.builder(
            controller: _scrollController,
            cacheExtent: 450,
            padding: const EdgeInsets.all(10),
            physics: const AlwaysScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: ratio,
            ),
            itemCount: visibles.length + (hayMas ? 1 : 0),
            itemBuilder: (_, index) {
              if (index >= visibles.length) {
                return Center(
                  child: Text(
                    '${visibles.length}/${_ctrl.productosFiltrados.length}...',
                    style: TextStyle(
                        color: scheme.onSurfaceVariant, fontSize: 12),
                  ),
                );
              }
              final prod = visibles[index];
              return TarjetaProductoInventario(
                producto: prod,
                onTap: () => _mostrarDetalleProducto(prod),
              );
            },
          );
        },
      ),
    );
  }
}
