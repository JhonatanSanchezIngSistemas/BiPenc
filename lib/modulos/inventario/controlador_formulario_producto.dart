import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:bipenc/base/constantes/categorias_producto.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_inventario.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'componentes/borrador_presentacion.dart';
import 'componentes/persistencia_formulario_producto.dart';

export 'componentes/persistencia_formulario_producto.dart'
    show ResultadoGuardadoProducto;

/// Controlador de estado y campos del formulario de creación/edición de productos.
class ControladorFormularioProducto extends ChangeNotifier {
  final Producto? productoInicial;
  final String? initialSku;

  final skuCtrl = TextEditingController();
  final nombreCtrl = TextEditingController();
  final marcaCtrl = TextEditingController();
  final precioBaseCtrl = TextEditingController();
  final precioMayoristaCtrl = TextEditingController();
  final precioEspecialCtrl = TextEditingController();
  final descripcionCtrl = TextEditingController();
  final stockCtrl = TextEditingController();
  final pisoCtrl = TextEditingController(text: 'Piso 3');
  final cajaCtrl = TextEditingController();
  final campanaCtrl = TextEditingController();
  final List<BorradorPresentacion> presentacionesExtra = [];

  String categoriaSeleccionada = CategoriasProducto.lista.first;
  List<String> categoriasDinamicas =
      List<String>.from(CategoriasProducto.lista);
  List<String> marcasSugeridas = const [];

  File? imagenFinal;
  XFile? ultimoCapturado;
  bool isProcesandoImagen = false;

  bool get isEditing => productoInicial != null;
  bool get tieneFotoDisponible =>
      imagenFinal != null ||
      (productoInicial?.imagenPath != null &&
          productoInicial!.imagenPath!.isNotEmpty);

  ControladorFormularioProducto({this.productoInicial, this.initialSku}) {
    _inicializarCampos();
  }

  void _inicializarCampos() {
    if (isEditing) {
      final p = productoInicial!;
      skuCtrl.text = p.skuCode.trim().isNotEmpty ? p.skuCode.trim() : p.id;
      nombreCtrl.text = p.nombre;
      marcaCtrl.text = p.marca;
      precioBaseCtrl.text = p.precioBase.toStringAsFixed(2);
      precioMayoristaCtrl.text = p.precioMayorista.toStringAsFixed(2);
      precioEspecialCtrl.text = p.precioEspecial.toStringAsFixed(2);
      descripcionCtrl.text = p.descripcion ?? '';
      stockCtrl.text = p.stockActual > 0 ? p.stockActual.toString() : '';
      pisoCtrl.text = p.pisoAlmacen ?? 'Piso 3';
      cajaCtrl.text = p.cajaContenedor ?? '';
      campanaCtrl.text = p.campanaTemporada ?? '';
      categoriaSeleccionada = p.categoria;
      for (final pres in p.presentaciones) {
        if (pres.id == 'unid' || pres.id == 'mayo' || pres.id == 'espe') {
          continue;
        }
        presentacionesExtra.add(BorradorPresentacion(
          nombre: pres.name,
          factor: pres.conversionFactor.toStringAsFixed(0),
          precio: pres.getPriceByType('NORMAL').toStringAsFixed(2),
        ));
      }
      if (p.imagenPath != null && !p.imagenPath!.startsWith('http')) {
        imagenFinal = File(p.imagenPath!);
      }
    } else if (initialSku != null && initialSku!.isNotEmpty) {
      skuCtrl.text = initialSku!;
    }
  }

  Future<void> cargarCatalogosAuxiliares() async {
    await Future.wait([cargarCategorias(), cargarMarcas()]);
  }

  Future<void> cargarCategorias() async {
    try {
      final cats = await ServicioBackend.obtenerCategorias();
      if (cats.isNotEmpty) {
        categoriasDinamicas = List<String>.from(cats);
        if (!categoriasDinamicas.contains(categoriaSeleccionada)) {
          categoriaSeleccionada = categoriasDinamicas.first;
        }
        notifyListeners();
      }
    } catch (e) {
      RegistroApp.error('Error cargando categorías: $e', tag: 'INVENTORY');
    }
  }

  Future<void> cargarMarcas() async {
    try {
      final brands = await ServicioInventario().getAllBrands();
      if (brands.isNotEmpty) {
        marcasSugeridas = brands;
        notifyListeners();
      }
    } catch (e) {
      RegistroApp.error('Error cargando marcas: $e', tag: 'INVENTORY');
    }
  }

  void setCategoria(String value) {
    categoriaSeleccionada = value;
    notifyListeners();
  }

  Future<void> agregarCategoria(String? nueva) async {
    if (nueva != null && nueva.isNotEmpty) {
      try {
        await ServicioBackend.agregarCategoria(nueva);
      } catch (e) {
        RegistroApp.warning('No se pudo subir categoría de inmediato: $e',
            tag: 'INVENTORY');
      }
      categoriasDinamicas = {...categoriasDinamicas, nueva}.toList()..sort();
      categoriaSeleccionada = nueva;
    } else if (categoriasDinamicas.isNotEmpty &&
        !categoriasDinamicas.contains(categoriaSeleccionada)) {
      categoriaSeleccionada = categoriasDinamicas.first;
    }
    notifyListeners();
  }

  void sugerirDescripcionRapida() {
    final nombre = nombreCtrl.text.trim();
    if (nombre.isEmpty) return;
    final marca =
        marcaCtrl.text.trim().isEmpty ? 'Genérica' : marcaCtrl.text.trim();
    final categoria = categoriaSeleccionada.trim().isEmpty
        ? 'General'
        : categoriaSeleccionada.trim();
    descripcionCtrl.text =
        '$nombre de marca $marca para uso en $categoria. Producto editable y sujeto a actualización de precio/presentación.';
  }

  void agregarPresentacion() {
    presentacionesExtra.add(BorradorPresentacion());
    notifyListeners();
  }

  void eliminarPresentacion(int index) {
    presentacionesExtra[index].dispose();
    presentacionesExtra.removeAt(index);
    notifyListeners();
  }

  void limpiarParaSiguienteFoto() {
    nombreCtrl.clear();
    skuCtrl.clear();
    precioBaseCtrl.clear();
    imagenFinal = null;
    ultimoCapturado = null;
    notifyListeners();
  }

  DatosFormularioProducto _capturarDatos() => DatosFormularioProducto(
        sku: skuCtrl.text,
        nombre: nombreCtrl.text,
        marca: marcaCtrl.text,
        categoria: categoriaSeleccionada,
        descripcion: descripcionCtrl.text,
        precioBaseRaw: precioBaseCtrl.text,
        precioMayoristaRaw: precioMayoristaCtrl.text,
        precioEspecialRaw: precioEspecialCtrl.text,
        stockRaw: stockCtrl.text,
        piso: pisoCtrl.text,
        caja: cajaCtrl.text,
        campana: campanaCtrl.text,
        presentacionesExtra: presentacionesExtra,
        imagenFinal: imagenFinal,
        productoInicial: productoInicial,
      );

  /// Guarda un producto en estado BORRADOR (flujo rápido con foto).
  Future<({Producto? producto, String? error})> guardarBorradorRapido() async {
    if (!tieneFotoDisponible) {
      return (
        producto: null,
        error: 'Captura o selecciona una foto primero para el borrador',
      );
    }
    return PersistenciaFormularioProducto.guardarBorrador(_capturarDatos());
  }

  /// Valida y guarda un producto completo (SQLite + Supabase).
  Future<ResultadoGuardadoProducto> guardarProductoCompleto() =>
      PersistenciaFormularioProducto.guardarCompleto(_capturarDatos());

  @override
  void dispose() {
    skuCtrl.dispose();
    nombreCtrl.dispose();
    marcaCtrl.dispose();
    precioBaseCtrl.dispose();
    precioMayoristaCtrl.dispose();
    precioEspecialCtrl.dispose();
    for (final p in presentacionesExtra) {
      p.dispose();
    }
    descripcionCtrl.dispose();
    stockCtrl.dispose();
    pisoCtrl.dispose();
    cajaCtrl.dispose();
    campanaCtrl.dispose();
    super.dispose();
  }
}
