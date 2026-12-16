import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:bipenc/servicios/servicio_camara.dart';
import 'package:bipenc/servicios/servicio_procesamiento_imagen.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_inventario.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:bipenc/ui/modales/modal_escaner.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';

import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:intl/intl.dart';
import 'package:bipenc/base/constantes/estados_producto.dart';
import 'package:bipenc/base/constantes/categorias_producto.dart';
import 'componentes/borrador_presentacion.dart';
import 'componentes/campos_formulario_producto.dart';
import 'componentes/modal_camara_producto.dart';
import 'componentes/seccion_foto_producto.dart';
import 'componentes/seccion_datos_producto.dart';
import 'componentes/seccion_precios_presentaciones.dart';

class PantallaFormularioProducto extends StatefulWidget {
  final Producto? producto;
  final String? initialSku;
  const PantallaFormularioProducto({super.key, this.producto, this.initialSku});

  @override
  State<PantallaFormularioProducto> createState() => _PantallaFormularioProductoState();
}

class _PantallaFormularioProductoState extends State<PantallaFormularioProducto> {
  final _formKey = GlobalKey<FormState>();

  // Campos del nuevo modelo
  final _skuCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _marcaCtrl = TextEditingController();
  final _precioBaseCtrl = TextEditingController();
  final _precioMayoristaCtrl = TextEditingController();
  final _precioEspecialCtrl = TextEditingController();
  final List<BorradorPresentacion> _presentacionesExtra = [];
  final _descripcionCtrl = TextEditingController();
  final _stockCtrl = TextEditingController();
  final _pisoCtrl = TextEditingController(text: 'Piso 3');
  final _cajaCtrl = TextEditingController();
  final _campanaCtrl = TextEditingController();
  String _categoriaSeleccionada = CategoriasProducto.lista.first;
  List<String> _categoriasDinamicas =
      List<String>.from(CategoriasProducto.lista);
  List<String> _marcasSugeridas = const [];
  bool get _isEditing => widget.producto != null;

  // Imagen
  final ServicioCamara _cameraService = ServicioCamara();
  final ServicioProcesamientoImagen _imageService = ServicioProcesamientoImagen();
  File? _imagenFinal;
  bool _isCameraReady = false;
  bool _isProcesandoImagen = false;
  XFile? _ultimoCapturado;

  static const _kNuevaCategoriaStr = '+ Nueva Categoría...';

  @override
  void initState() {
    super.initState();
    _initCamera();
    _cargarCategorias();

    if (_isEditing) {
      final p = widget.producto!;
      _skuCtrl.text = p.skuCode.trim().isNotEmpty ? p.skuCode.trim() : p.id;
      _nombreCtrl.text = p.nombre;
      _marcaCtrl.text = p.marca;
      _precioBaseCtrl.text = p.precioBase.toStringAsFixed(2);
      _precioMayoristaCtrl.text = p.precioMayorista.toStringAsFixed(2);
      _precioEspecialCtrl.text = p.precioEspecial.toStringAsFixed(2);
      _descripcionCtrl.text = p.descripcion ?? '';
      _stockCtrl.text = p.stockActual > 0 ? p.stockActual.toString() : '';
      _pisoCtrl.text = p.pisoAlmacen ?? 'Piso 3';
      _cajaCtrl.text = p.cajaContenedor ?? '';
      _campanaCtrl.text = p.campanaTemporada ?? '';
      _categoriaSeleccionada = p.categoria;
      _cargarPresentacionesExtra(p);
      if (p.imagenPath != null) {
        if (p.imagenPath!.startsWith('http')) {
          // Si es URL, se manejará en el Widget de imagen (NetworkImage)
        } else {
          _imagenFinal = File(p.imagenPath!);
        }
      }
    } else {
      // Si se llegó desde el POS con un SKU escaneado, pre-rellenar
      if (widget.initialSku != null && widget.initialSku!.isNotEmpty) {
        _skuCtrl.text = widget.initialSku!;
      } else {
        _skuCtrl.text = '';
      }
    }
    _cargarMarcas();
  }

  Future<void> _cargarCategorias() async {
    try {
      final cats = await ServicioBackend.obtenerCategorias();
      if (cats.isNotEmpty && mounted) {
        setState(() {
          _categoriasDinamicas = List<String>.from(cats);
          // Verificar si la seleccionada sigue siendo válida
          if (!_categoriasDinamicas.contains(_categoriaSeleccionada)) {
            _categoriaSeleccionada = _categoriasDinamicas.first;
          }
        });
      }
    } catch (e) {
      RegistroApp.error('Error cargando categorías: $e', tag: 'INVENTORY');
    }
  }

  Future<void> _cargarMarcas() async {
    try {
      final brands = await ServicioInventario().getAllBrands();
      if (mounted && brands.isNotEmpty) {
        setState(() => _marcasSugeridas = brands);
      }
    } catch (e) {
      RegistroApp.error('Error cargando marcas: $e', tag: 'INVENTORY');
    }
  }

  void _cargarPresentacionesExtra(Producto p) {
    for (final pres in p.presentaciones) {
      if (pres.id == 'unid' || pres.id == 'mayo' || pres.id == 'espe') continue;
      _presentacionesExtra.add(
        BorradorPresentacion(
          nombre: pres.name,
          factor: pres.conversionFactor.toStringAsFixed(0),
          precio: pres.getPriceByType('NORMAL').toStringAsFixed(2),
        ),
      );
    }
  }

  Future<void> _initCamera() async {
    await _cameraService.initialize();
    if (mounted) {
      final ready = _cameraService.controller?.value.isInitialized == true;
      setState(() => _isCameraReady = ready);
    }
  }

  @override
  void dispose() {
    _skuCtrl.dispose();
    _nombreCtrl.dispose();
    _marcaCtrl.dispose();
    _precioBaseCtrl.dispose();
    _precioMayoristaCtrl.dispose();
    _precioEspecialCtrl.dispose();
    for (final p in _presentacionesExtra) {
      p.dispose();
    }
    _descripcionCtrl.dispose();
    _stockCtrl.dispose();
    _pisoCtrl.dispose();
    _cajaCtrl.dispose();
    _campanaCtrl.dispose();
    _cameraService.dispose();
    super.dispose();
  }

  // ── Captura + Recorte Real ─────────────────────────────────────────────

  Future<void> _seleccionarFuenteFoto() async {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => _buildModalFuente(ctx),
    );
  }

  Widget _buildModalFuente(BuildContext ctx) {
    return SafeArea(
      child: Wrap(
        children: [
          _buildOpcionFuente(ctx, Icons.camera_alt, 'Tomar foto con cámara', _tomarFotoCamara),
          _buildOpcionFuente(ctx, Icons.photo_library, 'Seleccionar de galería / archivos', _seleccionarFotoGaleria),
        ],
      ),
    );
  }

  Widget _buildOpcionFuente(BuildContext ctx, IconData icon, String title, VoidCallback action) {
    return ListTile(
      leading: Icon(icon, color: Colors.teal),
      title: Text(title),
      onTap: () {
        Navigator.pop(ctx);
        action();
      },
    );
  }

  Future<void> _tomarFotoCamara() async {
    if (!_isCameraReady) {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.camera);
      if (picked != null) {
        _ultimoCapturado = picked;
        await _procesarImagen(picked);
      }
      return;
    }
    final XFile? captured = await showModalBottomSheet<XFile>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      builder: (ctx) => ModalCamaraProducto(cameraService: _cameraService),
    );
    if (captured == null) return;
    _ultimoCapturado = captured;
    await _procesarImagen(captured);
  }

  Future<void> _seleccionarFotoGaleria() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      _ultimoCapturado = picked;
      await _procesarImagen(picked);
    } catch (e) {
      _mostrarErrorProcesamiento('Error al abrir galería: $e');
    }
  }

  Future<void> _procesarImagen(XFile captured, {Point<int>? touchPoint}) async {
    setState(() => _isProcesandoImagen = true);
    try {
      final compressed = await _imageService.comprimirImagen(captured);
      final inputPath = (compressed ?? captured).path;
      final recortado = await _ejecutarSegmentacion(inputPath, touchPoint);
      final optimizado = await _imageService.optimizarProductoWebP(
        recortado ?? File(inputPath),
        maxDimension: 800,
        maxKiloBytes: 100,
      );
      final finalFile = await _persistirImagenLocal(optimizado);
      _limpiarTemp([if (compressed != null) compressed.path]);
      _actualizarEstadoImagen(finalFile, recortado != null);
    } catch (e) {
      setState(() => _isProcesandoImagen = false);
      _mostrarErrorProcesamiento('Error al procesar imagen: $e');
    }
  }

  Future<File?> _ejecutarSegmentacion(String path, Point<int>? pt) async {
    final ml = await _imageService.recorteFondo(path, tolerance: 60, touchPoint: pt, useMLKit: true);
    if (ml != null) return ml;
    return _imageService.recorteFondo(path, tolerance: 70, touchPoint: pt, useMLKit: false);
  }

  Future<File> _persistirImagenLocal(File temp) async {
    final docDir = await getApplicationDocumentsDirectory();
    final target = '${docDir.path}/prod_${DateTime.now().millisecondsSinceEpoch}.webp';
    return temp.copy(target);
  }

  void _actualizarEstadoImagen(File file, bool exitoRecorte) {
    setState(() {
      _imagenFinal = file;
      _isProcesandoImagen = false;
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(exitoRecorte
          ? '✅ Fondo eliminado y optimizado a WebP (< 100 KB)'
          : '⚠️ Optimizado a WebP (< 100 KB) sin recorte.'),
      backgroundColor: exitoRecorte ? Colors.teal : Colors.orange,
    ));
  }

  void _mostrarErrorProcesamiento(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(mensaje),
      backgroundColor: Colors.red,
    ));
  }

  void _limpiarTemp(List<String> paths) {
    for (final p in paths) {
      try {
        File(p).deleteSync();
      } catch (_) {}
    }
  }

  // ── Guardar Borrador Rápido (Solo Foto) ────────────────────────────────

  Producto _construirProductoBorrador(String sku, String? imagenPath) {
    final horaMin = DateFormat('HH:mm dd/MM').format(DateTime.now());
    final nom = _nombreCtrl.text.trim().isEmpty
        ? 'Prenda Borrador ($horaMin)'
        : _nombreCtrl.text.trim();
    final marca = _marcaCtrl.text.trim().isEmpty ? 'Jean Claudio' : _marcaCtrl.text.trim();
    final precio = double.tryParse(_precioBaseCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final stock = int.tryParse(_stockCtrl.text.trim()) ?? 0;
    final currentId = widget.producto?.id ?? '';
    final pId = _isEditing && !currentId.startsWith('LOCAL-') ? currentId : sku;

    return Producto(
      id: pId,
      skuCode: sku,
      nombre: nom,
      marca: marca,
      categoria: _categoriaSeleccionada,
      presentaciones: [
        Presentacion(
          id: 'unid',
          skuCode: sku,
          name: 'Unidad',
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: precio)],
        ),
      ],
      imagenPath: imagenPath,
      descripcion: _descripcionCtrl.text.trim(),
      estado: EstadoProducto.borrador,
      pisoAlmacen: _pisoCtrl.text.trim().isEmpty ? null : _pisoCtrl.text.trim(),
      cajaContenedor: _cajaCtrl.text.trim().isEmpty ? null : _cajaCtrl.text.trim(),
      campanaTemporada: _campanaCtrl.text.trim().isEmpty ? null : _campanaCtrl.text.trim(),
      stockActual: stock,
    );
  }

  void _limpiarParaSiguienteFoto() {
    setState(() {
      _nombreCtrl.clear();
      _skuCtrl.clear();
      _precioBaseCtrl.clear();
      _imagenFinal = null;
      _ultimoCapturado = null;
    });
    _tomarFotoCamara();
  }

  Future<void> _guardarBorradorRapido({bool siguienteFoto = false}) async {
    if (_imagenFinal == null && (widget.producto?.imagenPath == null || widget.producto!.imagenPath!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Captura o selecciona una foto primero para el borrador'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final randSku = 'JC-${DateTime.now().millisecondsSinceEpoch % 100000}';
    final sku = _skuCtrl.text.trim().isEmpty ? randSku : _skuCtrl.text.trim().toUpperCase();

    String? imgPath = _imagenFinal?.path ?? widget.producto?.imagenPath;
    if (_imagenFinal != null) {
      try {
        final uploaded = await ServicioBackend.subirImagen(_imagenFinal!);
        if (uploaded != null && uploaded.isNotEmpty) imgPath = uploaded;
      } catch (e) {
        RegistroApp.warning('Guardando imagen localmente: $e', tag: 'INVENTORY');
      }
    }

    final product = _construirProductoBorrador(sku, imgPath);
    await ServicioDbLocal.upsertProducto(product);
    unawaited(ServicioDbLocal.logAudit(
      accion: 'CREAR_BORRADOR',
      usuario: ServicioSesion().perfil?.alias,
      detalle: 'SKU $sku stock ${product.stockActual} ubicacion ${product.ubicacionDisplay}',
    ));
    try {
      await ServicioInventario().saveFullProduct(product);
    } catch (_) {}

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Borrador guardado: ${product.nombre}'),
        backgroundColor: Colors.teal,
        duration: const Duration(seconds: 2),
      ),
    );

    if (siguienteFoto) {
      _limpiarParaSiguienteFoto();
    } else {
      context.pop(true);
    }
  }

  // ── Guardar Producto ───────────────────────────────────────────────────

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    // Validar que haya imagen antes de guardar (opcional pero recomendado)
    // Si no hay imagen, continuamos con imagenUrl vacío

    // Construir SKU: si el usuario lo dejó vacío, auto-generamos uno con prefijo JC
    final sku = _skuCtrl.text.trim().isEmpty
        ? 'JC-${DateTime.now().millisecondsSinceEpoch % 100000}'
        : _skuCtrl.text.trim();
    final normalizedSku = sku.toUpperCase();

    // ✅ NUEVO: Validar que el SKU sea único (a menos que estemos editando)
    if (!_isEditing) {
      try {
        final (skuExists, existingId) =
            await ServicioInventario().validateUniqueness(normalizedSku);

        if (skuExists && mounted) {
          // SKU ya existe. Ofrecer opciones
          final shouldEditExisting = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: Colors.grey.shade900,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Row(children: [
                Icon(Icons.warning, color: Colors.amber),
                SizedBox(width: 8),
                Text('SKU Duplicado', style: TextStyle(color: Colors.white)),
              ]),
              content: Text(
                'El código "$sku" ya existe en el sistema (ID: $existingId).\n\n'
                '¿Deseas editar el producto existente o usar otro código?',
                style: const TextStyle(color: Colors.white70),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Usar otro código',
                      style: TextStyle(color: Colors.white54)),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Colors.orange),
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('Editar existente'),
                ),
              ],
            ),
          );

          if (shouldEditExisting == true) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Cargando producto $existingId...'),
                  backgroundColor: Colors.blue,
                ),
              );

              // Cargar el producto completo y navegar a edición
              final p =
                  await ServicioInventario().getProductById(existingId ?? '');
              if (mounted && p != null) {
                // Reemplazamos la ruta actual con el editor del producto existente
                context.pushReplacement('/inventario/editar', extra: p);
              }
            }
          }
          return; // No continuar con el guardado
        }
      } catch (e) {
        // Error validando SKU (probablemente red)
        RegistroApp.warning('Error validando SKU (continuando): $e',
            tag: 'INVENTORY');
      }
    }

    final precioBase =
        double.tryParse(_precioBaseCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final precioMayorista =
        double.tryParse(_precioMayoristaCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final precioEspecial =
        double.tryParse(_precioEspecialCtrl.text.replaceAll(',', '.')) ?? 0.0;

    if (precioBase <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('El precio base debe ser mayor a 0'),
            backgroundColor: Colors.red),
      );
      return;
    }

    final presentaciones = <Presentacion>[
      Presentacion(
        id: 'unid',
        skuCode: normalizedSku,
        name: 'Unidad',
        conversionFactor: 1,
        barcode: normalizedSku,
        prices: [PuntoPrecio(type: 'NORMAL', amount: precioBase)],
      ),
      if (precioMayorista > 0)
        Presentacion(
          id: 'mayo',
          skuCode: '$normalizedSku-MAYO',
          name: 'Mayorista',
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: precioMayorista)],
        ),
      if (precioEspecial > 0)
        Presentacion(
          id: 'espe',
          skuCode: '$normalizedSku-ESPE',
          name: 'Especial',
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: precioEspecial)],
        ),
    ];

    for (int i = 0; i < _presentacionesExtra.length; i++) {
      final draft = _presentacionesExtra[i];
      final nombre = draft.nombreCtrl.text.trim();
      final factor =
          double.tryParse(draft.factorCtrl.text.trim().replaceAll(',', '.')) ??
              0;
      final precio =
          double.tryParse(draft.precioCtrl.text.trim().replaceAll(',', '.')) ??
              0;

      if (nombre.isEmpty && factor <= 0 && precio <= 0) continue;
      if (nombre.isEmpty || factor <= 1 || precio <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Cada presentación adicional requiere nombre, factor > 1 y precio > 0'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final nameSlug = nombre
          .toUpperCase()
          .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
          .replaceAll(RegExp(r'_+'), '_')
          .replaceAll(RegExp(r'^_|_$'), '');
      final presId = 'pres_${i + 1}';

      presentaciones.add(
        Presentacion(
          id: presId,
          skuCode: '$normalizedSku-$nameSlug',
          name: nombre,
          conversionFactor: factor,
          prices: [PuntoPrecio(type: 'NORMAL', amount: precio)],
        ),
      );
    }

    // Normalizamos: nuevos productos usan SKU como ID para evitar desalineación id/sku.
    final currentId = widget.producto?.id ?? '';
    final productId = _isEditing
        ? (currentId.startsWith('LOCAL-') ? normalizedSku : currentId)
        : normalizedSku;

    String? imagenPath = _imagenFinal?.path ?? widget.producto?.imagenPath;
    if (_imagenFinal != null) {
      try {
        final uploaded = await ServicioBackend.subirImagen(_imagenFinal!);
        if (uploaded != null && uploaded.isNotEmpty) {
          imagenPath = uploaded;
        }
      } catch (e) {
        RegistroApp.warning(
            'No se pudo subir imagen ahora, se conserva local: $e',
            tag: 'INVENTORY');
      }
    }

    final stock = int.tryParse(_stockCtrl.text.trim()) ?? 0;
    final product = Producto(
      id: productId,
      skuCode: normalizedSku,
      nombre: _nombreCtrl.text.trim(),
      marca: _marcaCtrl.text.trim(),
      categoria: _categoriaSeleccionada,
      presentaciones: presentaciones,
      imagenPath: imagenPath,
      descripcion: _descripcionCtrl.text.trim(),
      estado: 'VERIFICADO',
      pisoAlmacen: _pisoCtrl.text.trim().isEmpty ? null : _pisoCtrl.text.trim(),
      cajaContenedor: _cajaCtrl.text.trim().isEmpty ? null : _cajaCtrl.text.trim(),
      campanaTemporada: _campanaCtrl.text.trim().isEmpty ? null : _campanaCtrl.text.trim(),
      stockActual: stock,
    );

    try {
      await ServicioDbLocal.upsertProducto(product);
      final stockAnterior = widget.producto?.stockActual ?? 0;
      if (_isEditing) {
        unawaited(ServicioDbLocal.logAudit(
          accion: 'EDITAR_PRODUCTO',
          usuario: ServicioSesion().perfil?.alias,
          detalle:
              'SKU $normalizedSku nombre ${_nombreCtrl.text.trim()} precioBase ${_precioBaseCtrl.text} stock $stockAnterior->$stock',
        ));
      } else if (stock > 0) {
        unawaited(ServicioDbLocal.logAudit(
          accion: 'CREAR_PRODUCTO',
          usuario: ServicioSesion().perfil?.alias,
          detalle: 'SKU $normalizedSku stockInicial $stock',
        ));
      }

      // AGREGAR: Sincronizar a Supabase (no bloquea si falla)
      try {
        await ServicioInventario().saveFullProduct(product);
        RegistroApp.info('✅ Producto sincronizado a Supabase: ${product.skuCode}',
            tag: 'INVENTORY');
      } catch (supError) {
        RegistroApp.warning(
            '⚠️ Guardado local OK, pero falló Supabase: $supError',
            tag: 'INVENTORY');
        // Continuar (se sincronizará después con T1.5 background sync)
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('✅ Producto guardado'),
              backgroundColor: Colors.teal),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error al guardar: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  // ── UI ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar Producto' : 'Registrar Producto'),
        backgroundColor: Colors.grey.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: 'Guardar Borrador (solo foto)',
            onPressed: _isProcesandoImagen ? null : () => _guardarBorradorRapido(siguienteFoto: false),
          ),
          IconButton(
            icon: const Icon(Icons.add_a_photo_outlined),
            tooltip: 'Guardar y Tomar Siguiente Foto',
            onPressed: _isProcesandoImagen ? null : () => _guardarBorradorRapido(siguienteFoto: true),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isProcesandoImagen ? null : _guardar,
        backgroundColor: Colors.teal,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.save),
        label: const Text('Guardar',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SeccionFotoProducto(
              imagenLocal: _imagenFinal,
              imagenUrl: widget.producto?.imagenPath,
              isProcesando: _isProcesandoImagen,
              onTomarFoto: _isProcesandoImagen ? null : _seleccionarFuenteFoto,
              onReintentarRecorte: _ultimoCapturado == null
                  ? null
                  : () => _procesarImagen(_ultimoCapturado!),
              onToggleFlash: () async {
                await ServicioCamara().toggleFlash();
                setState(() {});
              },
            ),
            if (_imagenFinal != null || (widget.producto?.imagenPath != null && widget.producto!.imagenPath!.isNotEmpty)) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade900.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.shade700, width: 0.8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.flash_on, color: Colors.amberAccent, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Foto lista. Puedes guardar borrador y nombrar o poner precios después.',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.amber.shade700,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      onPressed: () => _guardarBorradorRapido(siguienteFoto: true),
                      child: const Text('Guardar y Siguiente', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            SeccionDatosProducto(
              skuCtrl: _skuCtrl,
              nombreCtrl: _nombreCtrl,
              marcaCtrl: _marcaCtrl,
              descripcionCtrl: _descripcionCtrl,
              marcasSugeridas: _marcasSugeridas,
              categorias: _categoriasDinamicas,
              categoriaSeleccionada: _categoriaSeleccionada,
              nuevaCategoriaLabel: _kNuevaCategoriaStr,
              onEscanearSku: () async {
                final code = await openScanner(context, title: 'Escanear SKU');
                if (code != null) setState(() => _skuCtrl.text = code);
              },
              onNuevaCategoria: _mostrarDialogoSumaCategoria,
              onCategoriaSeleccionada: (value) =>
                  setState(() => _categoriaSeleccionada = value),
              onEliminarCategoria: _categoriaSeleccionada.isEmpty
                  ? () {}
                  : _intentarEliminarCategoriaActual,
              puedeEliminarCategoria: _categoriaSeleccionada.isNotEmpty,
              onSugerirDescripcion: _sugerirDescripcionRapida,
              onSeleccionarMarca: (m) =>
                  setState(() => _marcaCtrl.text = m),
            ),
            _buildSeccionAlmacenYStock(),
            const SizedBox(height: 14),
            SeccionPreciosPresentaciones(
              precioBaseCtrl: _precioBaseCtrl,
              precioMayoristaCtrl: _precioMayoristaCtrl,
              precioEspecialCtrl: _precioEspecialCtrl,
              presentaciones: _presentacionesExtra,
              onAgregarPresentacion: () {
                setState(() => _presentacionesExtra.add(BorradorPresentacion()));
              },
              onEliminarPresentacion: (index) {
                setState(() {
                  _presentacionesExtra[index].dispose();
                  _presentacionesExtra.removeAt(index);
                });
              },
            ),
            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }

  Widget _buildSeccionAlmacenYStock() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: Colors.tealAccent, size: 20),
              SizedBox(width: 8),
              Text(
                'Almacén, Caja y Conteo Físico',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CamposFormularioProducto.campoNumero(
                  _stockCtrl,
                  'Stock Inicial (Unids)',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CamposFormularioProducto.campo(
                  _pisoCtrl,
                  'Piso / Almacén',
                  Icons.layers_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CamposFormularioProducto.campo(
                  _cajaCtrl,
                  'Caja / Contenedor',
                  Icons.all_inbox_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CamposFormularioProducto.campo(
                  _campanaCtrl,
                  'Campaña / Temporada',
                  Icons.event_note_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _mostrarDialogoSumaCategoria() async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Nueva Categoría',
            style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Ej: Termos, Regalos...',
            hintStyle: TextStyle(color: Colors.white24),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCELAR')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('AÑADIR'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      try {
        await ServicioBackend.agregarCategoria(result);
      } catch (e) {
        RegistroApp.warning('No se pudo subir categoría de inmediato: $e',
            tag: 'INVENTORY');
      }

      setState(() {
        if (!_categoriasDinamicas.contains(result)) {
          _categoriasDinamicas.add(result);
        }
        _categoriasDinamicas = _categoriasDinamicas.toSet().toList();
        _categoriasDinamicas.sort();
        _categoriaSeleccionada = result;
      });
    } else {
      // Si canceló, volvemos a la primera válida
      if (_categoriasDinamicas.isNotEmpty &&
          !_categoriasDinamicas.contains(_categoriaSeleccionada)) {
        setState(() => _categoriaSeleccionada = _categoriasDinamicas.first);
      }
    }
  }

  void _sugerirDescripcionRapida() {
    final nombre = _nombreCtrl.text.trim();
    if (nombre.isEmpty) return;
    final marca =
        _marcaCtrl.text.trim().isEmpty ? 'Genérica' : _marcaCtrl.text.trim();
    final categoria = _categoriaSeleccionada.trim().isEmpty
        ? 'General'
        : _categoriaSeleccionada.trim();
    _descripcionCtrl.text =
        '$nombre de marca $marca para uso en $categoria. Producto editable y sujeto a actualización de precio/presentación.';
  }

  Future<void> _intentarEliminarCategoriaActual() async {
    final categoria = _categoriaSeleccionada.trim();
    if (categoria.isEmpty) return;

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Eliminar categoría',
            style: TextStyle(color: Colors.white)),
        content: Text(
          'Se intentará eliminar "$categoria" si no tiene productos asociados.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmado != true) return;

    final eliminado =
        await ServicioBackend.eliminarCategoriaSiNoEstaEnUso(categoria);
    if (!mounted) return;
    if (!eliminado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo eliminar: categoría en uso o sin conexión'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    await _cargarCategorias();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Categoría "$categoria" eliminada')),
    );
  }

}
