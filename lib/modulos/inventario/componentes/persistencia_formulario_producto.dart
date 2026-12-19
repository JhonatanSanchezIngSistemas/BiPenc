import 'dart:async';
import 'package:intl/intl.dart';
import 'package:bipenc/base/constantes/estados_producto.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_inventario.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'modelos_formulario_producto.dart';

export 'modelos_formulario_producto.dart';

/// Orquesta la validación, subida de imagen y persistencia local/remota
/// de productos y borradores del formulario.
class PersistenciaFormularioProducto {
  static Future<({Producto? producto, String? error})> guardarBorrador(
    DatosFormularioProducto datos,
  ) async {
    final randSku = 'JC-${DateTime.now().millisecondsSinceEpoch % 100000}';
    final sku = datos.sku.trim().isEmpty ? randSku : datos.sku.trim().toUpperCase();
    final imgPath = await _resolverImagenPath(datos);

    final horaMin = DateFormat('HH:mm dd/MM').format(DateTime.now());
    final nom = datos.nombre.trim().isEmpty
        ? 'Prenda Borrador ($horaMin)'
        : datos.nombre.trim();
    final marca =
        datos.marca.trim().isEmpty ? 'Jean Claudio' : datos.marca.trim();
    final precio =
        double.tryParse(datos.precioBaseRaw.replaceAll(',', '.')) ?? 0.0;
    final stock = int.tryParse(datos.stockRaw.trim()) ?? 0;
    final currentId = datos.productoInicial?.id ?? '';
    final pId =
        datos.isEditing && !currentId.startsWith('LOCAL-') ? currentId : sku;

    final product = Producto(
      id: pId,
      skuCode: sku,
      nombre: nom,
      marca: marca,
      categoria: datos.categoria,
      presentaciones: [
        Presentacion(
          id: 'unid',
          skuCode: sku,
          name: 'Unidad',
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: precio)],
        ),
      ],
      imagenPath: imgPath,
      descripcion: datos.descripcion.trim(),
      estado: EstadoProducto.borrador,
      pisoAlmacen: _nullIfEmpty(datos.piso),
      cajaContenedor: _nullIfEmpty(datos.caja),
      campanaTemporada: _nullIfEmpty(datos.campana),
      stockActual: stock,
    );

    await ServicioDbLocal.upsertProducto(product);
    unawaited(ServicioDbLocal.logAudit(
      accion: 'CREAR_BORRADOR',
      usuario: ServicioSesion().perfil?.alias,
      detalle:
          'SKU $sku stock ${product.stockActual} ubicacion ${product.ubicacionDisplay}',
    ));
    try {
      await ServicioInventario().saveFullProduct(product);
    } catch (e, st) {
      RegistroApp.warn('Error sincronizando borrador $sku a inventario remoto',
          tag: 'INVENTORY', error: e, stackTrace: st);
    }
    return (producto: product, error: null);
  }

  static Future<ResultadoGuardadoProducto> guardarCompleto(
    DatosFormularioProducto datos,
  ) async {
    final sku = datos.sku.trim().isEmpty
        ? 'JC-${DateTime.now().millisecondsSinceEpoch % 100000}'
        : datos.sku.trim();
    final normalizedSku = sku.toUpperCase();

    if (!datos.isEditing) {
      try {
        final (skuExists, existingId) =
            await ServicioInventario().validateUniqueness(normalizedSku);
        if (skuExists) {
          return ResultadoGuardadoProducto.duplicado(sku, existingId);
        }
      } catch (e, st) {
        RegistroApp.warn(
          'Error validando SKU (continuando)',
          tag: 'INVENTORY',
          error: e,
          stackTrace: st,
        );
      }
    }

    final precioBase =
        double.tryParse(datos.precioBaseRaw.replaceAll(',', '.')) ?? 0.0;
    if (precioBase <= 0) {
      return const ResultadoGuardadoProducto.error(
          'El precio base debe ser mayor a 0');
    }

    final presentaciones =
        _construirPresentaciones(datos, normalizedSku, precioBase);
    if (presentaciones == null) {
      return const ResultadoGuardadoProducto.error(
          'Cada presentación adicional requiere nombre, factor > 1 y precio > 0');
    }

    final currentId = datos.productoInicial?.id ?? '';
    final productId = datos.isEditing
        ? (currentId.startsWith('LOCAL-') ? normalizedSku : currentId)
        : normalizedSku;
    final imagenPath = await _resolverImagenPath(datos);
    final stock = int.tryParse(datos.stockRaw.trim()) ?? 0;

    final product = Producto(
      id: productId,
      skuCode: normalizedSku,
      nombre: datos.nombre.trim(),
      marca: datos.marca.trim(),
      categoria: datos.categoria,
      presentaciones: presentaciones,
      imagenPath: imagenPath,
      descripcion: datos.descripcion.trim(),
      estado: 'VERIFICADO',
      pisoAlmacen: _nullIfEmpty(datos.piso),
      cajaContenedor: _nullIfEmpty(datos.caja),
      campanaTemporada: _nullIfEmpty(datos.campana),
      stockActual: stock,
    );

    try {
      await ServicioDbLocal.upsertProducto(product);
      _registrarAuditoriaGuardado(datos, normalizedSku, stock);
      try {
        await ServicioInventario().saveFullProduct(product);
        RegistroApp.info('Producto sincronizado a Supabase: ${product.skuCode}',
            tag: 'INVENTORY');
      } catch (supError, st) {
        RegistroApp.warn(
          'Guardado local OK, pero falló Supabase',
          tag: 'INVENTORY',
          error: supError,
          stackTrace: st,
        );
      }
      return const ResultadoGuardadoProducto.exito();
    } catch (e, st) {
      RegistroApp.error(
        'Error al guardar producto $normalizedSku',
        tag: 'INVENTORY',
        error: e,
        stackTrace: st,
      );
      return ResultadoGuardadoProducto.error('Error al guardar: $e');
    }
  }

  static List<Presentacion>? _construirPresentaciones(
    DatosFormularioProducto datos,
    String normalizedSku,
    double precioBase,
  ) {
    final mayorista =
        double.tryParse(datos.precioMayoristaRaw.replaceAll(',', '.')) ?? 0.0;
    final especial =
        double.tryParse(datos.precioEspecialRaw.replaceAll(',', '.')) ?? 0.0;
    final list = <Presentacion>[
      Presentacion(
        id: 'unid',
        skuCode: normalizedSku,
        name: 'Unidad',
        conversionFactor: 1,
        barcode: normalizedSku,
        prices: [PuntoPrecio(type: 'NORMAL', amount: precioBase)],
      ),
      if (mayorista > 0)
        Presentacion(
          id: 'mayo',
          skuCode: '$normalizedSku-MAYO',
          name: 'Mayorista',
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: mayorista)],
        ),
      if (especial > 0)
        Presentacion(
          id: 'espe',
          skuCode: '$normalizedSku-ESPE',
          name: 'Especial',
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: especial)],
        ),
    ];

    for (var i = 0; i < datos.presentacionesExtra.length; i++) {
      final draft = datos.presentacionesExtra[i];
      final nombre = draft.nombreCtrl.text.trim();
      final factor =
          double.tryParse(draft.factorCtrl.text.trim().replaceAll(',', '.')) ?? 0;
      final precio =
          double.tryParse(draft.precioCtrl.text.trim().replaceAll(',', '.')) ?? 0;
      if (nombre.isEmpty && factor <= 0 && precio <= 0) continue;
      if (nombre.isEmpty || factor <= 1 || precio <= 0) return null;
      final slug = nombre
          .toUpperCase()
          .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
          .replaceAll(RegExp(r'_+'), '_')
          .replaceAll(RegExp(r'^_|_$'), '');
      list.add(Presentacion(
        id: 'pres_${i + 1}',
        skuCode: '$normalizedSku-$slug',
        name: nombre,
        conversionFactor: factor,
        prices: [PuntoPrecio(type: 'NORMAL', amount: precio)],
      ));
    }
    return list;
  }

  static Future<String?> _resolverImagenPath(
      DatosFormularioProducto datos) async {
    final prevUrl = datos.productoInicial?.imagenPath;
    var imgPath = datos.imagenFinal?.path ?? prevUrl;
    if (datos.imagenFinal != null) {
      try {
        final uploaded = await ServicioBackend.subirImagen(datos.imagenFinal!);
        if (uploaded != null && uploaded.isNotEmpty) {
          imgPath = uploaded;
          if (prevUrl != null && prevUrl != uploaded) {
            unawaited(ServicioBackend.eliminarImagenPorUrl(prevUrl));
          }
        }
      } catch (e, st) {
        RegistroApp.warn(
          'No se pudo subir imagen ahora, se conserva local',
          tag: 'INVENTORY',
          error: e,
          stackTrace: st,
        );
      }
    }
    return imgPath;
  }

  static void _registrarAuditoriaGuardado(
    DatosFormularioProducto datos,
    String normalizedSku,
    int stock,
  ) {
    final stockAnterior = datos.productoInicial?.stockActual ?? 0;
    if (datos.isEditing) {
      unawaited(ServicioDbLocal.logAudit(
        accion: 'EDITAR_PRODUCTO',
        usuario: ServicioSesion().perfil?.alias,
        detalle:
            'SKU $normalizedSku nombre ${datos.nombre.trim()} precioBase ${datos.precioBaseRaw} stock $stockAnterior->$stock',
      ));
    } else if (stock > 0) {
      unawaited(ServicioDbLocal.logAudit(
        accion: 'CREAR_PRODUCTO',
        usuario: ServicioSesion().perfil?.alias,
        detalle: 'SKU $normalizedSku stockInicial $stock',
      ));
    }
  }

  static String? _nullIfEmpty(String value) =>
      value.trim().isEmpty ? null : value.trim();
}
