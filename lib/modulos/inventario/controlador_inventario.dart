import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/utilidades/completitud_producto.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Controlador de estado para el catálogo de inventario: carga local,
/// sincronización remota, búsqueda con sinónimos, filtros dinámicos y paginación.
class ControladorInventario extends ChangeNotifier {
  static const int pasoPaginacion = 24;

  List<Producto> _productosBase = [];
  List<Producto> _productosFiltrados = [];
  int _limiteVisible = pasoPaginacion;
  String _filtroActivo = 'Todos';
  String _queryActual = '';
  List<String> _filtrosDinamicos = const ['Todos'];

  List<Producto> get productosBase => _productosBase;
  List<Producto> get productosFiltrados => _productosFiltrados;
  List<Producto> get visibles =>
      _productosFiltrados.take(_limiteVisible).toList();
  bool get hayMas => _limiteVisible < _productosFiltrados.length;
  String get filtroActivo => _filtroActivo;
  String get queryActual => _queryActual;
  List<String> get filtrosDinamicos => _filtrosDinamicos;

  int get totalBorradoresConFoto => _productosBase
      .where((p) =>
          p.estado == 'BORRADOR' &&
          p.imagenPath != null &&
          p.imagenPath!.isNotEmpty)
      .length;

  List<Producto> get borradoresConFoto => _productosBase
      .where((p) =>
          p.estado == 'BORRADOR' &&
          p.imagenPath != null &&
          p.imagenPath!.isNotEmpty)
      .toList();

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

  /// Carga productos desde SQLite local. Retorna mensaje de error o null.
  Future<String?> cargarProductos() async {
    if (kIsWeb) return null;
    try {
      final prods = await ServicioDbLocal.buscarLocal('');
      _productosBase = prods;
      _reconstruirFiltros(prods);
      _productosFiltrados = _aplicarFiltros(prods, _queryActual);
      notifyListeners();
      return null;
    } catch (e) {
      RegistroApp.error('Error cargando inventario local',
          tag: 'INVENTARIO', error: e);
      return 'Error cargando productos locales';
    }
  }

  /// Sincroniza con Supabase y recarga la caché local. Retorna mensaje de error o null.
  Future<String?> sincronizar() async {
    if (kIsWeb) return null;
    try {
      await ServicioBackend.sincronizarProductos();
      await cargarProductos();
      return null;
    } catch (e) {
      RegistroApp.error('Error sincronizando inventario',
          tag: 'INVENTARIO', error: e);
      return 'No se pudo sincronizar ahora. Mostrando datos locales.';
    }
  }

  /// Actualiza la lista en memoria desde el stream de Supabase sin pisar caché si viene vacío.
  void aplicarStreamRemoto(List<Map<String, dynamic>> raw) {
    if (raw.isEmpty) return;
    final updatedProds = raw.map(ServicioBackend.mapToProducto).toList();
    _reconstruirFiltros(updatedProds);
    _productosBase = updatedProds;
    if (_queryActual.isEmpty && _filtroActivo == 'Todos') {
      _productosFiltrados = updatedProds;
    } else {
      _productosFiltrados = _aplicarFiltros(updatedProds, _queryActual);
    }
  }

  /// Filtra el catálogo en memoria por texto de búsqueda.
  void filtrarPorTexto(String query) {
    _queryActual = query;
    _limiteVisible = pasoPaginacion;
    _productosFiltrados = _aplicarFiltros(_productosBase, query);
    notifyListeners();
  }

  /// Cambia el chip de filtro activo y reinicia la paginación visible.
  void seleccionarFiltro(String categoria) {
    final activo = _filtroActivo == categoria;
    _limiteVisible = pasoPaginacion;
    _filtroActivo = activo && categoria != 'Todos' ? 'Todos' : categoria;
    _productosFiltrados = _aplicarFiltros(_productosBase, _queryActual);
    notifyListeners();
  }

  /// Incrementa el límite de ítems renderizados en scroll infinito.
  void cargarMas() {
    if (_limiteVisible >= _productosFiltrados.length) return;
    _limiteVisible += pasoPaginacion;
    notifyListeners();
  }

  /// Elimina un producto en SQLite, registra auditoría y recarga el catálogo.
  Future<String?> eliminarProducto(Producto producto) async {
    try {
      await ServicioDbLocal.eliminarProducto(producto.id,
          sku: producto.skuCode);
      unawaited(ServicioBackend.eliminarImagenPorUrl(producto.imagenPath));
      await ServicioDbLocal.logAudit(
        accion: 'ELIMINAR_PRODUCTO',
        usuario: ServicioSesion().perfil?.alias,
        detalle: 'SKU ${producto.skuCode} (${producto.nombre})',
      );
      await cargarProductos();
      return null;
    } catch (e) {
      RegistroApp.error('Error eliminando producto',
          tag: 'INVENTARIO', error: e);
      return 'No se pudo eliminar el producto';
    }
  }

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
}
