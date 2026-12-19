import 'dart:math';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_camara.dart';
import 'package:bipenc/servicios/servicio_inventario.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/ui/modales/modal_escaner.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'componentes/dialogos_formulario_producto.dart';
import 'componentes/modal_camara_producto.dart';
import 'componentes/seccion_almacen_stock.dart';
import 'componentes/seccion_datos_producto.dart';
import 'componentes/seccion_foto_producto.dart';
import 'componentes/seccion_precios_presentaciones.dart';
import 'componentes/servicio_foto_formulario.dart';
import 'controlador_formulario_producto.dart';

/// Formulario de registro y edición completa o en borrador rápido de productos.
class PantallaFormularioProducto extends StatefulWidget {
  final Producto? producto;
  final String? initialSku;

  const PantallaFormularioProducto({super.key, this.producto, this.initialSku});

  @override
  State<PantallaFormularioProducto> createState() =>
      _PantallaFormularioProductoState();
}

class _PantallaFormularioProductoState
    extends State<PantallaFormularioProducto> {
  static const _kNuevaCategoriaStr = '+ Nueva Categoría...';

  final _formKey = GlobalKey<FormState>();
  final ServicioCamara _cameraService = ServicioCamara();
  final ServicioFotoFormulario _fotoService = ServicioFotoFormulario();
  late final ControladorFormularioProducto _ctrl;
  bool _isCameraReady = false;

  @override
  void initState() {
    super.initState();
    _ctrl = ControladorFormularioProducto(
      productoInicial: widget.producto,
      initialSku: widget.initialSku,
    );
    _initCamera();
    _ctrl.cargarCatalogosAuxiliares();
  }

  Future<void> _initCamera() async {
    await _cameraService.initialize();
    if (!mounted) return;
    setState(() =>
        _isCameraReady = _cameraService.controller?.value.isInitialized == true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _cameraService.dispose();
    super.dispose();
  }

  void _seleccionarFuenteFoto() => mostrarSelectorFuenteFoto(
        context,
        onCamara: _tomarFotoCamara,
        onGaleria: _seleccionarFotoGaleria,
      );

  Future<void> _tomarFotoCamara() async {
    XFile? captured;
    if (!_isCameraReady) {
      captured = await ImagePicker().pickImage(source: ImageSource.camera);
    } else {
      captured = await showModalBottomSheet<XFile>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.black,
        builder: (_) => ModalCamaraProducto(cameraService: _cameraService),
      );
    }
    if (captured == null) return;
    _ctrl.ultimoCapturado = captured;
    await _procesarImagen(captured);
  }

  Future<void> _seleccionarFotoGaleria() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      _ctrl.ultimoCapturado = picked;
      await _procesarImagen(picked);
    } catch (e, st) {
      RegistroApp.error(
        'Error al seleccionar foto de galería',
        tag: 'INVENTORY',
        error: e,
        stackTrace: st,
      );
      _mostrarSnack('Error al abrir galería: $e', TokensColor.error);
    }
  }

  Future<void> _procesarImagen(XFile captured, {Point<int>? touchPoint}) async {
    setState(() => _ctrl.isProcesandoImagen = true);
    try {
      final res =
          await _fotoService.procesarImagen(captured, touchPoint: touchPoint);
      if (!mounted) return;
      setState(() {
        _ctrl.imagenFinal = res.file;
        _ctrl.isProcesandoImagen = false;
      });
      _mostrarSnack(
        res.exitoRecorte
            ? 'Fondo eliminado y optimizado a WebP (< 100 KB)'
            : 'Optimizado a WebP (< 100 KB) sin recorte.',
        res.exitoRecorte ? TokensColor.exito : TokensColor.advertencia,
      );
    } catch (e, st) {
      RegistroApp.error(
        'Error al procesar imagen de producto',
        tag: 'INVENTORY',
        error: e,
        stackTrace: st,
      );
      if (mounted) setState(() => _ctrl.isProcesandoImagen = false);
      _mostrarSnack('Error al procesar imagen: $e', TokensColor.error);
    }
  }

  Future<void> _guardarBorradorRapido({bool siguienteFoto = false}) async {
    final res = await _ctrl.guardarBorradorRapido();
    if (!mounted) return;
    if (res.error != null) {
      _mostrarSnack(res.error!, TokensColor.advertencia);
      return;
    }
    _mostrarSnack(
        'Borrador guardado: ${res.producto!.nombre}', TokensColor.exito,
        duration: const Duration(seconds: 2));
    if (siguienteFoto) {
      _ctrl.limpiarParaSiguienteFoto();
      _tomarFotoCamara();
    } else {
      context.pop(true);
    }
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final res = await _ctrl.guardarProductoCompleto();
    if (!mounted) return;
    if (res.skuDuplicadoCodigo != null) {
      final editar = await mostrarDialogoSkuDuplicado(context,
          sku: res.skuDuplicadoCodigo!, existingId: res.skuDuplicadoId);
      if (editar && mounted) {
        _mostrarSnack('Cargando producto ${res.skuDuplicadoId}...',
            Theme.of(context).colorScheme.primary);
        final p = await ServicioInventario().getProductById(res.skuDuplicadoId ?? '');
        if (mounted && p != null) context.pushReplacement('/inventario/editar', extra: p);
      }
      return;
    }
    if (!res.ok) {
      _mostrarSnack(res.error ?? 'Error al guardar', TokensColor.error);
      return;
    }
    _mostrarSnack('Producto guardado', TokensColor.exito);
    context.pop(true);
  }

  Future<void> _nuevaCategoria() async =>
      _ctrl.agregarCategoria(await mostrarDialogoNuevaCategoria(context));

  Future<void> _eliminarCategoriaActual() async {
    final categoria = _ctrl.categoriaSeleccionada.trim();
    if (categoria.isEmpty) return;
    if (!await mostrarDialogoEliminarCategoria(context, categoria) || !mounted) return;
    final eliminado = await ServicioBackend.eliminarCategoriaSiNoEstaEnUso(categoria);
    if (!mounted) return;
    if (!eliminado) {
      _mostrarSnack('No se pudo eliminar: categoría en uso o sin conexión',
          TokensColor.advertencia);
      return;
    }
    await _ctrl.cargarCategorias();
    if (mounted) {
      _mostrarSnack('Categoría "$categoria" eliminada', TokensColor.exito);
    }
  }

  void _mostrarSnack(String msg, Color color,
      {Duration duration = const Duration(seconds: 3)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, duration: duration),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return ListenableBuilder(
      listenable: _ctrl,
      builder: (context, _) => Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(_ctrl.isEditing ? 'Editar Producto' : 'Registrar Producto'),
          backgroundColor: cs.surface,
          foregroundColor: cs.onSurface,
          actions: [
            IconButton(
              icon: const Icon(Icons.bookmark_add_outlined),
              tooltip: 'Guardar Borrador (solo foto)',
              onPressed: _ctrl.isProcesandoImagen ? null : () => _guardarBorradorRapido(),
            ),
            IconButton(
              icon: const Icon(Icons.add_a_photo_outlined),
              tooltip: 'Guardar y Tomar Siguiente Foto',
              onPressed: _ctrl.isProcesandoImagen
                  ? null
                  : () => _guardarBorradorRapido(siguienteFoto: true),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _ctrl.isProcesandoImagen ? null : _guardar,
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          icon: const Icon(Icons.save),
          label: const Text('Guardar', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SeccionFotoProducto(
                imagenLocal: _ctrl.imagenFinal,
                imagenUrl: widget.producto?.imagenPath,
                isProcesando: _ctrl.isProcesandoImagen,
                onTomarFoto:
                    _ctrl.isProcesandoImagen ? null : _seleccionarFuenteFoto,
                onReintentarRecorte: _ctrl.ultimoCapturado == null
                    ? null
                    : () => _procesarImagen(_ctrl.ultimoCapturado!),
                onToggleFlash: () async {
                  await ServicioCamara().toggleFlash();
                  if (mounted) setState(() {});
                },
              ),
              if (_ctrl.tieneFotoDisponible) ...[
                const SizedBox(height: 12),
                BannerBorradorRapidoFoto(
                  onGuardarYSiguiente: () =>
                      _guardarBorradorRapido(siguienteFoto: true),
                ),
              ],
              const SizedBox(height: 24),
              SeccionDatosProducto(
                skuCtrl: _ctrl.skuCtrl,
                nombreCtrl: _ctrl.nombreCtrl,
                marcaCtrl: _ctrl.marcaCtrl,
                descripcionCtrl: _ctrl.descripcionCtrl,
                marcasSugeridas: _ctrl.marcasSugeridas,
                categorias: _ctrl.categoriasDinamicas,
                categoriaSeleccionada: _ctrl.categoriaSeleccionada,
                nuevaCategoriaLabel: _kNuevaCategoriaStr,
                onEscanearSku: () async {
                  final code = await openScanner(context, title: 'Escanear SKU');
                  if (code != null) setState(() => _ctrl.skuCtrl.text = code);
                },
                onNuevaCategoria: _nuevaCategoria,
                onCategoriaSeleccionada: _ctrl.setCategoria,
                onEliminarCategoria: _ctrl.categoriaSeleccionada.isEmpty
                    ? () {}
                    : _eliminarCategoriaActual,
                puedeEliminarCategoria: _ctrl.categoriaSeleccionada.isNotEmpty,
                onSugerirDescripcion: _ctrl.sugerirDescripcionRapida,
                onSeleccionarMarca: (m) => setState(() => _ctrl.marcaCtrl.text = m),
              ),
              SeccionAlmacenStock(
                stockCtrl: _ctrl.stockCtrl,
                pisoCtrl: _ctrl.pisoCtrl,
                cajaCtrl: _ctrl.cajaCtrl,
                campanaCtrl: _ctrl.campanaCtrl,
              ),
              const SizedBox(height: 14),
              SeccionPreciosPresentaciones(
                precioBaseCtrl: _ctrl.precioBaseCtrl,
                precioMayoristaCtrl: _ctrl.precioMayoristaCtrl,
                precioEspecialCtrl: _ctrl.precioEspecialCtrl,
                presentaciones: _ctrl.presentacionesExtra,
                onAgregarPresentacion: _ctrl.agregarPresentacion,
                onEliminarPresentacion: _ctrl.eliminarPresentacion,
              ),
              const SizedBox(height: 90),
            ],
          ),
        ),
      ),
    );
  }
}
