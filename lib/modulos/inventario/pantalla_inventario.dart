import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_etiqueta_pdf.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:bipenc/utilidades/completitud_producto.dart';
import '../../ui/indicador_conectividad.dart';
import '../../ui/comun/imagen_robusta.dart';
import '../../ui/diseno/tokens.dart';
import 'componentes/modal_procesar_borradores_ia.dart';

import 'package:bipenc/ui/modales/modal_escaner.dart';

class PantallaInventario extends StatefulWidget {
  const PantallaInventario({super.key});

  @override
  State<PantallaInventario> createState() => _PantallaInventarioState();
}

class _PantallaInventarioState extends State<PantallaInventario> {
  static const int _pasoPaginacion = 24;
  List<Producto> _productosBase = [];
  List<Producto> _productosFiltrados = [];
  int _limiteVisible = _pasoPaginacion;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  String _filtroActivo = 'Todos';
  List<String> _filtrosDinamicos = const ['Todos'];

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
    super.dispose();
  }

  void _onScrollInventario() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 320 &&
        _limiteVisible < _productosFiltrados.length) {
      setState(() => _limiteVisible += _pasoPaginacion);
    }
  }

  Future<void> _sincronizar() async {
    if (kIsWeb) return;
    try {
      // Sincronización proactiva (Fix #2)
      await ServicioBackend.sincronizarProductos();
      if (mounted) {
        await _cargarProductos();
      }
    } catch (e) {
      RegistroApp.error('Error sincronizando inventario',
          tag: 'INVENTARIO', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('No se pudo sincronizar ahora. Mostrando datos locales.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  Future<void> _cargarProductos() async {
    if (kIsWeb) return;
    try {
      final prods = await ServicioDbLocal.buscarLocal(
          ''); // Vacío trae todos (o top según service)
      if (mounted) {
        setState(() {
          _productosBase = prods;
          _reconstruirFiltros(prods);
          _productosFiltrados = _aplicarFiltros(prods, _searchController.text);
        });
      }
    } catch (e) {
      RegistroApp.error('Error cargando inventario local',
          tag: 'INVENTARIO', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error cargando productos locales'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  int get _totalBorradoresConFoto => _productosBase
      .where((p) => p.estado == 'BORRADOR' && p.imagenPath != null && p.imagenPath!.isNotEmpty)
      .length;

  List<Producto> get _borradoresConFoto => _productosBase
      .where((p) => p.estado == 'BORRADOR' && p.imagenPath != null && p.imagenPath!.isNotEmpty)
      .toList();

  void _abrirModalProcesamientoIa() {
    final borradores = _borradoresConFoto;
    if (borradores.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => ModalProcesarBorradoresIa(
        borradores: borradores,
        onCompletado: () {
          _cargarProductos();
          _sincronizar();
        },
      ),
    );
  }

  static const Map<String, List<String>> _sinonimosBusqueda = {
    'vincha': ['diadema', 'tiara', 'balaca', 'cintillo'],
    'diadema': ['vincha', 'tiara', 'balaca'],
    'mascara': ['careta', 'antifaz', 'rostro'],
    'careta': ['mascara', 'antifaz'],
    'antifaz': ['mascara', 'careta'],
    'peluca': ['cabello', 'pelo', 'afro', 'melena'],
    'luz': ['luces', 'led', 'neon', 'iluminacion'],
    'luces': ['luz', 'led', 'neon'],
    'led': ['luz', 'luces', 'neon'],
    'gorro': ['sombrero', 'visera', 'boina', 'bonete'],
    'sombrero': ['gorro', 'visera', 'copa'],
    'alas': ['angel', 'hada', 'mariposa', 'demonio'],
    'navidad': ['navideno', 'navidena', 'noel', 'reno', 'santa', 'adviento'],
    'noel': ['santa', 'navidad', 'papa'],
    'santa': ['noel', 'papa', 'navidad'],
  };

  bool _esNavidad(Producto p) {
    final camp = (p.campanaTemporada ?? '').toUpperCase();
    final img = (p.imagenPath ?? '').toLowerCase();
    final nom = p.nombre.toLowerCase();
    return camp.contains('NAVIDAD') ||
        img.contains('/navidad/') ||
        nom.contains('navidad') ||
        nom.contains('navideñ');
  }

  String _normalizarTexto(String input) {
    return input
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n');
  }

  List<Producto> _aplicarFiltros(List<Producto> base, String query) {
    final busqueda = _normalizarTexto(query.trim());
    final filtrados = base.where((prod) {
      if (busqueda.isNotEmpty) return _coincideBusqueda(prod, busqueda);
      return _cumpleFiltroActivo(prod);
    }).toList();

    if (busqueda.isEmpty && _filtroActivo == 'Todos') {
      filtrados.sort((a, b) {
        final aNav = _esNavidad(a) ? 0 : 1;
        final bNav = _esNavidad(b) ? 0 : 1;
        return aNav.compareTo(bNav);
      });
    }
    return filtrados;
  }

  bool _cumpleFiltroActivo(Producto prod) {
    if (_filtroActivo == 'Todos') return true;
    if (_filtroActivo == 'Navidad') return _esNavidad(prod);
    if (_filtroActivo == 'Halloween') {
      final camp = (prod.campanaTemporada ?? '').toUpperCase();
      final img = (prod.imagenPath ?? '').toLowerCase();
      return camp.contains('HALLOWEEN') || img.contains('/halloween/');
    }
    if (_filtroActivo == 'Con stock') return prod.stockActual > 0;
    if (_filtroActivo == 'Sin precio') return prod.precioBase <= 0;
    if (_filtroActivo == 'Incompletos') {
      return CompletitudProducto.esIncompleto(prod);
    }
    if (_filtroActivo == 'Stock bajo') {
      return prod.stockActual > 0 && prod.stockActual <= 5;
    }
    if (_filtroActivo == 'Borradores') return prod.estado == 'BORRADOR';
    return prod.categoria.toLowerCase() == _filtroActivo.toLowerCase();
  }

  bool _coincideBusqueda(Producto prod, String q) {
    final haystack = _normalizarTexto([
      prod.nombre,
      prod.skuCode,
      prod.id,
      prod.marca,
      prod.categoria,
      prod.descripcion ?? '',
      prod.campanaTemporada ?? '',
      prod.pisoAlmacen ?? '',
    ].join(' '));

    if (haystack.contains(q)) return true;
    final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    return tokens.every((token) {
      if (haystack.contains(token)) return true;
      final syns = _sinonimosBusqueda[token];
      return syns != null && syns.any(haystack.contains);
    });
  }

  void _reconstruirFiltros(List<Producto> productos) {
    final categorias = <String>{};
    for (final p in productos) {
      if (p.categoria.trim().isNotEmpty) categorias.add(p.categoria.trim());
    }
    final tieneBorradores = productos.any((p) => p.estado == 'BORRADOR');
    final tieneStock = productos.any((p) => p.stockActual > 0);
    final tieneSinPrecio = productos.any((p) => p.precioBase <= 0);
    final tieneIncompletos = productos.any(CompletitudProducto.esIncompleto);

    _filtrosDinamicos = [
      'Todos',
      'Navidad',
      'Halloween',
      if (tieneIncompletos) 'Incompletos',
      if (tieneSinPrecio) 'Sin precio',
      if (tieneStock) 'Con stock',
      if (tieneStock) 'Stock bajo',
      if (tieneBorradores) 'Borradores',
      ...categorias.toList()..sort(),
    ];
    if (!_filtrosDinamicos.contains(_filtroActivo)) {
      _filtroActivo = 'Todos';
    }
  }

  void _filtrarInventario(String query) {
    setState(() {
      _limiteVisible = _pasoPaginacion;
      _productosFiltrados = _aplicarFiltros(_productosBase, query);
    });
  }

  void _mostrarDetalleProducto(Producto producto) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TokensColor.superficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _DetalleProductoSheet(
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
    if (!ServicioSesion().puedeGestionarProductos) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solo un Administrador puede eliminar productos.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Eliminar Producto', style: TextStyle(color: Colors.white))
          ],
        ),
        content: Text(
            '¿Seguro que deseas borrar "${producto.nombre}"?\nID: ${producto.id}\n\nEsta acción es irreversible.',
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar',
                  style: TextStyle(color: Colors.white54))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmado == true) {
      try {
        await ServicioDbLocal.eliminarProducto(producto.id,
            sku: producto.skuCode);
        await ServicioDbLocal.logAudit(
          accion: 'ELIMINAR_PRODUCTO',
          usuario: ServicioSesion().perfil?.alias,
          detalle: 'SKU ${producto.skuCode} (${producto.nombre})',
        );
        await _cargarProductos();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('✅ "${producto.nombre}" eliminado')),
          );
        }
      } catch (e) {
        RegistroApp.error('Error eliminando producto',
            tag: 'INVENTARIO', error: e);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo eliminar el producto'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    }
  }

  Future<void> _imprimirEtiquetasFiltradas() async {
    if (_productosFiltrados.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No hay productos en la vista para etiquetar'),
            backgroundColor: Colors.orange),
      );
      return;
    }

    final prods = _productosFiltrados;
    final selected = List<bool>.filled(prods.length, true);
    final cantidades = List<int>.filled(prods.length, 1);

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: const Text('Selecciona productos y cantidades',
              style: TextStyle(color: Colors.white)),
          content: SizedBox(
            width: 360,
            height: 420,
            child: ListView.builder(
              itemCount: prods.length,
              itemBuilder: (ctx, i) {
                final p = prods[i];
                return CheckboxListTile(
                  value: selected[i],
                  onChanged: (v) =>
                      setStateDialog(() => selected[i] = v ?? false),
                  title: Text(
                    p.nombre,
                    style: const TextStyle(color: Colors.white),
                    maxLines: 2,
                  ),
                  subtitle: Row(
                    children: [
                      const Text('Copias:', style: TextStyle(color: Colors.white54)),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 64,
                        child: TextFormField(
                          initialValue: cantidades[i].toString(),
                          keyboardType:
                              const TextInputType.numberWithOptions(signed: false),
                          style: const TextStyle(color: Colors.white),
                          onChanged: (v) {
                            final n = int.tryParse(v) ?? 1;
                            setStateDialog(() => cantidades[i] = n.clamp(1, 30));
                          },
                        ),
                      ),
                    ],
                  ),
                  activeColor: Colors.teal,
                  controlAffinity: ListTileControlAffinity.leading,
                );
              },
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Generar'),
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    if (confirmado != true) return;

    final listaExpandida = <Producto>[];
    for (var i = 0; i < prods.length; i++) {
      if (!selected[i]) continue;
      for (var k = 0; k < cantidades[i]; k++) {
        listaExpandida.add(prods[i]);
      }
    }
    if (listaExpandida.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Debes seleccionar al menos un producto'),
            backgroundColor: Colors.orange),
      );
      return;
    }

    try {
      final pdf = await ServicioEtiquetaPdf.generateEtiquetasPdf(listaExpandida);
      await ServicioEtiquetaPdf.share(pdf);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Etiquetas generadas con la selección elegida')),
        );
      }
    } catch (e) {
      RegistroApp.error('Error generando etiquetas', tag: 'ETIQUETAS', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generando etiquetas: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TokensColor.fondo,
      appBar: AppBar(
        backgroundColor: TokensColor.superficie,
        actions: [
          if (_totalBorradoresConFoto > 0)
            IconButton(
              tooltip: 'Procesar $_totalBorradoresConFoto fotos con IA',
              icon: const Icon(Icons.auto_awesome, color: Colors.amberAccent),
              onPressed: _abrirModalProcesamientoIa,
            ),
          StreamBuilder<bool>(
            stream: ServicioImpresion().connectionStream,
            initialData: ServicioImpresion().estaConectado,
            builder: (context, snap) {
              final conectada = snap.data == true;
              return IconButton(
                tooltip: conectada
                    ? 'Impresora conectada — Imprimir etiquetas'
                    : 'Impresora desconectada — Configurar',
                icon: Icon(
                  conectada ? Icons.print_rounded : Icons.print_disabled_rounded,
                  color: conectada ? TokensColor.primario : Colors.white38,
                ),
                onPressed: conectada
                    ? _imprimirEtiquetasFiltradas
                    : () => context.push('/settings/printer'),
              );
            },
          ),
          const ConectividadIndicador(),
        ],
        title: TextField(
          controller: _searchController,
          onChanged: _filtrarInventario,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Buscar por nombre, SKU o marca...',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
            border: InputBorder.none,
            icon: IconButton(
              icon: const Icon(Icons.qr_code_scanner, color: Colors.teal),
              onPressed: () async {
                final code =
                    await openScanner(context, title: 'Escanear para filtrar');
                if (code != null) {
                  _searchController.text = code;
                  _filtrarInventario(code);
                }
              },
            ),
            suffixIcon: IconButton(
              icon: const Icon(Icons.clear, color: Colors.white70),
              onPressed: () {
                _searchController.clear();
                _filtrarInventario('');
              },
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: _filtrosDinamicos.map((cat) {
                final activo = _filtroActivo == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    showCheckmark: false,
                    label: Text(
                      cat,
                      style: TextStyle(
                        color: activo
                            ? TokensColor.primario
                            : TokensColor.textoSecundario,
                        fontSize: 12,
                        fontWeight:
                            activo ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    selected: activo,
                    selectedColor:
                        TokensColor.primario.withValues(alpha: 0.18),
                    backgroundColor: Colors.white.withValues(alpha: 0.06),
                    side: BorderSide(
                      color: activo
                          ? TokensColor.primario
                          : Colors.white.withValues(alpha: 0.12),
                    ),
                    onSelected: (_) {
                      setState(() {
                        _limiteVisible = _pasoPaginacion;
                        _filtroActivo =
                            activo && cat != 'Todos' ? 'Todos' : cat;
                        _productosFiltrados = _aplicarFiltros(
                            _productosBase, _searchController.text);
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: ServicioBackend.streamProductos(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            if (_productosFiltrados.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_off,
                          color: Colors.orangeAccent, size: 42),
                      SizedBox(height: 10),
                      Text(
                        'Sin internet. Mostrando datos locales.',
                        style: TextStyle(color: Colors.white70),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              _productosBase.isEmpty) {
            return const Center(
                child: CircularProgressIndicator(color: Colors.teal));
          }

          if (snapshot.hasData) {
            // Actualizar cache local silenciosamente (Mission CTO: Real-time Sync)
            final List<Map<String, dynamic>> raw = snapshot.data!;
            // Importante: si nube devuelve vacío, NO pisar caché local.
            if (raw.isNotEmpty) {
              final List<Producto> updatedProds =
                  raw.map((row) => ServicioBackend.mapToProducto(row)).toList();
              _reconstruirFiltros(updatedProds);

              if (_searchController.text.isEmpty && _filtroActivo == 'Todos') {
                _productosBase = updatedProds;
                _productosFiltrados = updatedProds;
              } else {
                _productosBase = updatedProds;
                _productosFiltrados =
                    _aplicarFiltros(updatedProds, _searchController.text);
              }
            }
          }

          if (_productosFiltrados.isEmpty) {
            return _searchController.text.isEmpty
                ? _buildEmptyState()
                : const Center(
                    child: Text('No se encontraron coincidencias',
                        style: TextStyle(color: Colors.white24)));
          }

          return Column(
            children: [
              if (_totalBorradoresConFoto > 0)
                _buildBannerBorradoresIa(),
              if (snapshot.hasError)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: Colors.orange.withValues(alpha: 0.15),
                  child: const Row(
                    children: [
                      Icon(Icons.wifi_off,
                          size: 14, color: Colors.orangeAccent),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Modo offline: usando inventario local',
                          style: TextStyle(
                              color: Colors.orangeAccent, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _sincronizar,
                  color: Colors.teal,
                  backgroundColor: Colors.grey.shade900,
                  child: LayoutBuilder(
                    builder: (_, constraints) {
                      final w = constraints.maxWidth;
                      final cols = w < 540
                          ? 2
                          : (w < 840 ? 3 : (w / 210).floor().clamp(4, 6));
                      final ratio = w < 540 ? 0.72 : (w < 840 ? 0.78 : 0.82);
                      final visibles =
                          _productosFiltrados.take(_limiteVisible).toList();
                      final hayMas =
                          visibles.length < _productosFiltrados.length;
                      return GridView.builder(
                        controller: _scrollController,
                        cacheExtent: 450,
                        padding: const EdgeInsets.all(10),
                        physics: const AlwaysScrollableScrollPhysics(),
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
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
                                '${visibles.length}/${_productosFiltrados.length}...',
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 12),
                              ),
                            );
                          }
                          final prod = visibles[index];
                          return _ProductoCard(
                            producto: prod,
                            onTap: () => _mostrarDetalleProducto(prod),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: ServicioSesion().puedeGestionarProductos
          ? FloatingActionButton.extended(
              heroTag: 'fullAdd',
              backgroundColor: Colors.teal,
              foregroundColor: Colors.black,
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
  }

  Widget _buildBannerBorradoresIa() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.amber.shade900.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.amberAccent.shade400, width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$_totalBorradoresConFoto fotos en crudo listas para IA',
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.amberAccent.shade700,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            icon: const Icon(Icons.auto_fix_high, size: 16),
            label: const Text('Limpiar Fondos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
            onPressed: _abrirModalProcesamientoIa,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, size: 80, color: Colors.white12),
            SizedBox(height: 24),
            Text('Sin productos registrados',
                style: TextStyle(fontSize: 18, color: Colors.white54)),
            SizedBox(height: 12),
            Text('Usa "Completo" para registrar el primer producto.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white24, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

class _ProductoCard extends StatelessWidget {
  final Producto producto;
  final VoidCallback onTap;

  const _ProductoCard({
    required this.producto,
    required this.onTap,
  });

  static const ColorFilter _grisSinStock = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final stock = producto.stockActual;
    final sinStock = stock <= 0;
    final stockBajo = stock > 0 && stock <= 5;
    final etiquetaFaltante = CompletitudProducto.etiquetaCorta(producto);
    final incompleto = etiquetaFaltante.isNotEmpty;
    final borderColor = incompleto
        ? Colors.orangeAccent
        : (stockBajo ? Colors.redAccent : TokensColor.borde);

    final imagen = ImagenRobusta(
      imagePath: producto.imagenPath,
      width: 240,
      fit: BoxFit.cover,
    );

    return Card(
      color: TokensColor.superficie,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: TokensRadio.md,
        side: BorderSide(
          color: borderColor,
          width: incompleto ? 1.8 : (stockBajo ? 1.6 : 1),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: TokensColor.superficieElevada,
                    child: sinStock
                        ? Opacity(
                            opacity: 0.6,
                            child: ColorFiltered(
                              colorFilter: _grisSinStock,
                              child: imagen,
                            ),
                          )
                        : imagen,
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        sinStock
                            ? 'Sin stock'
                            : (stockBajo ? 'Pocos: $stock' : 'Stock: $stock'),
                        style: TextStyle(
                          color: sinStock
                              ? Colors.white60
                              : (stockBajo
                                  ? Colors.redAccent
                                  : TokensColor.primario),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (producto.estado == 'BORRADOR' || incompleto)
                    Positioned(
                      top: 6,
                      left: 6,
                      right: 68,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: incompleto
                                ? Colors.deepOrange.shade900
                                    .withValues(alpha: 0.9)
                                : Colors.amber.shade900.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.orangeAccent.withValues(alpha: 0.7),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            producto.estado == 'BORRADOR' && incompleto
                                ? 'BORRADOR · $etiquetaFaltante'
                                : (incompleto ? etiquetaFaltante : 'BORRADOR'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.orangeAccent,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    producto.nombre,
                    style: const TextStyle(
                      color: TokensColor.textoPrimario,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        producto.precioBase <= 0
                            ? 'Sin precio'
                            : 'S/.${producto.precioBase.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: producto.precioBase <= 0
                              ? Colors.amberAccent
                              : TokensColor.primario,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      if (producto.precioMayorista < producto.precioBase &&
                          producto.precioMayorista > 0)
                        Text(
                          'May S/.${producto.precioMayorista.toStringAsFixed(2)}',
                          style: const TextStyle(
                              color: Colors.amber, fontSize: 10),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetalleProductoSheet extends StatelessWidget {
  final Producto producto;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;
  final VoidCallback onAgregarVenta;

  const _DetalleProductoSheet({
    required this.producto,
    required this.onEditar,
    required this.onEliminar,
    required this.onAgregarVenta,
  });

  @override
  Widget build(BuildContext context) {
    final sesion = ServicioSesion();
    final rawRol = (sesion.perfil?.rol ?? '').toUpperCase();
    final esAlmacen = rawRol == RolesApp.server || rawRol == 'ALMACEN';
    final esAdmin = sesion.puedeGestionarProductos && !esAlmacen;
    final maxH = MediaQuery.of(context).size.height * 0.85;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _abrirImagenCompleta(context),
                child: Container(
                  width: double.infinity,
                  height: 230,
                  decoration: BoxDecoration(
                    color: TokensColor.superficieElevada,
                    borderRadius: TokensRadio.lg,
                    border: Border.all(color: TokensColor.borde),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ImagenRobusta(
                        imagePath: producto.imagenPath,
                        width: double.infinity,
                        height: 230,
                        fit: BoxFit.contain,
                        borderRadius: TokensRadio.lg,
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.zoom_out_map,
                            color: Colors.white70,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                producto.nombre,
                style: const TextStyle(
                  color: TokensColor.textoPrimario,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _chipInfo('SKU: ${producto.skuCode}'),
                  _chipInfo(producto.categoria),
                  if (producto.marca.isNotEmpty) _chipInfo(producto.marca),
                  if (producto.pisoAlmacen != null ||
                      producto.cajaContenedor != null)
                    _chipInfo(producto.ubicacionDisplay),
                ],
              ),
              const SizedBox(height: 12),
              if (CompletitudProducto.esIncompleto(producto)) ...[
                _buildAlertaIncompleto(
                    CompletitudProducto.faltantes(producto)),
                const SizedBox(height: 10),
              ],
              _buildPreciosYStock(),
              if (producto.descripcion != null &&
                  producto.descripcion!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  producto.descripcion!.trim(),
                  style: const TextStyle(
                    color: TokensColor.textoSecundario,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _buildAccionesPorRol(esAdmin: esAdmin, esAlmacen: esAlmacen),
            ],
          ),
        ),
      ),
    );
  }

  void _abrirImagenCompleta(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: ImagenRobusta(
                  imagePath: producto.imagenPath,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.of(ctx).padding.top + 12,
            right: 12,
            child: IconButton(
              onPressed: () => Navigator.pop(ctx),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.6),
              ),
              icon: const Icon(Icons.close, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipInfo(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: TokensColor.superficieElevada,
        borderRadius: TokensRadio.sm,
        border: Border.all(color: TokensColor.borde),
      ),
      child: Text(
        label,
        style: const TextStyle(color: TokensColor.textoSecundario, fontSize: 11),
      ),
    );
  }

  Widget _buildAlertaIncompleto(List<String> faltantes) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.deepOrange.shade900.withValues(alpha: 0.35),
        borderRadius: TokensRadio.md,
        border: Border.all(color: Colors.orangeAccent, width: 1.2),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: Colors.orangeAccent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Falta completar: ${faltantes.join(', ')}',
              style: const TextStyle(
                color: Colors.orangeAccent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreciosYStock() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TokensColor.superficieElevada,
        borderRadius: TokensRadio.md,
        border: Border.all(color: TokensColor.borde),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _datoCol('Unidad',
              producto.precioBase > 0 ? 'S/.${producto.precioBase.toStringAsFixed(2)}' : 'Sin precio',
              TokensColor.primario),
          if (producto.precioMayorista > 0)
            _datoCol('Mayorista', 'S/.${producto.precioMayorista.toStringAsFixed(2)}',
                Colors.amberAccent),
          _datoCol(
            'Stock',
            '${producto.stockActual}',
            producto.stockActual > 0 ? TokensColor.textoPrimario : Colors.redAccent,
          ),
        ],
      ),
    );
  }

  Widget _datoCol(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 11)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 15)),
      ],
    );
  }

  Widget _buildAccionesPorRol({required bool esAdmin, required bool esAlmacen}) {
    if (!esAdmin && !esAlmacen) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onAgregarVenta,
          icon: const Icon(Icons.add_shopping_cart),
          label: const Text('Agregar a venta'),
          style: ElevatedButton.styleFrom(
            backgroundColor: TokensColor.primario,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
      );
    }

    if (esAlmacen) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onEditar,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Editar producto'),
          style: ElevatedButton.styleFrom(
            backgroundColor: TokensColor.primario,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: onEditar,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: TokensColor.primario,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onAgregarVenta,
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('A venta'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: TokensColor.textoPrimario,
                  side: const BorderSide(color: TokensColor.borde),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: onEliminar,
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
            label: const Text('Eliminar producto',
                style: TextStyle(color: Colors.redAccent)),
          ),
        ),
      ],
    );
  }
}

// Eliminado _EditarProductoSheet legacy
