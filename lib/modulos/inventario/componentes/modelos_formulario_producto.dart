import 'dart:io';
import 'package:bipenc/datos/modelos/producto.dart';
import 'borrador_presentacion.dart';

/// Resultado del guardado completo de producto.
class ResultadoGuardadoProducto {
  final bool ok;
  final String? error;
  final String? skuDuplicadoId;
  final String? skuDuplicadoCodigo;

  const ResultadoGuardadoProducto.exito()
      : ok = true,
        error = null,
        skuDuplicadoId = null,
        skuDuplicadoCodigo = null;

  const ResultadoGuardadoProducto.error(this.error)
      : ok = false,
        skuDuplicadoId = null,
        skuDuplicadoCodigo = null;

  const ResultadoGuardadoProducto.duplicado(
    this.skuDuplicadoCodigo,
    this.skuDuplicadoId,
  )   : ok = false,
        error = null;
}

/// Snapshot inmutable de los campos del formulario de producto.
class DatosFormularioProducto {
  final String sku;
  final String nombre;
  final String marca;
  final String categoria;
  final String descripcion;
  final String precioBaseRaw;
  final String precioMayoristaRaw;
  final String precioEspecialRaw;
  final String stockRaw;
  final String piso;
  final String caja;
  final String campana;
  final List<BorradorPresentacion> presentacionesExtra;
  final File? imagenFinal;
  final Producto? productoInicial;

  const DatosFormularioProducto({
    required this.sku,
    required this.nombre,
    required this.marca,
    required this.categoria,
    required this.descripcion,
    required this.precioBaseRaw,
    required this.precioMayoristaRaw,
    required this.precioEspecialRaw,
    required this.stockRaw,
    required this.piso,
    required this.caja,
    required this.campana,
    required this.presentacionesExtra,
    required this.imagenFinal,
    required this.productoInicial,
  });

  bool get isEditing => productoInicial != null;
}
