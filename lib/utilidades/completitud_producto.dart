import '../datos/modelos/producto.dart';

/// Evalúa qué campos comerciales u operativos le faltan a un [Producto].
class CompletitudProducto {
  const CompletitudProducto._();

  /// Retorna la lista ordenada de campos faltantes en [producto].
  static List<String> faltantes(Producto producto) {
    final missing = <String>[];
    if (producto.precioBase <= 0) missing.add('Precio');
    if (producto.precioMayorista <= 0) missing.add('Mayorista');
    if (producto.stockActual <= 0) missing.add('Stock');
    if ((producto.descripcion ?? '').trim().isEmpty) missing.add('Detalle');
    if ((producto.imagenPath ?? '').trim().isEmpty) missing.add('Foto');
    return missing;
  }

  /// Indica si al [producto] le falta al menos un dato clave.
  static bool esIncompleto(Producto producto) => faltantes(producto).isNotEmpty;

  /// Genera una etiqueta corta para mostrar en badges de inventario.
  static String etiquetaCorta(Producto producto) {
    final list = faltantes(producto);
    if (list.isEmpty) return '';
    if (list.length == 1) return 'Falta ${list.first}';
    return 'Faltan ${list.length}: ${list.take(2).join(', ')}';
  }
}
