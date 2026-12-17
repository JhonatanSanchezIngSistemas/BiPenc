import 'dart:async';
import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';

/// Helpers puros de manipulación de ítems, reglas de volumen y auditoría
/// para los carritos del punto de venta.
class CajaCarritoHelper {
  /// Inserta o incrementa un producto en el carrito, moviéndolo al inicio
  /// y recalculando la regla de volumen dinámica.
  static void upsertItemCarrito(
    List<ItemCarrito> items,
    Producto product,
    Presentacion pres,
    int cantidad,
  ) {
    final idx = items.indexWhere(
      (i) => i.producto.id == product.id && i.presentacion.id == pres.id,
    );
    if (idx >= 0) {
      items[idx].cantidad += cantidad;
      final item = items.removeAt(idx);
      items.insert(0, item);
    } else {
      items.insert(
        0,
        ItemCarrito(producto: product, cantidad: cantidad, presentacion: pres),
      );
    }
    aplicarReglaVolumen(items, 0);
  }

  /// Crea un ítem genérico de venta rápida con precio manual bloqueado.
  static ItemCarrito crearItemGenerico({String? nombre, double? precio}) {
    final genericSku = 'GEN-${DateTime.now().millisecondsSinceEpoch % 10000}';
    final genericProduct = Producto(
      id: genericSku,
      skuCode: genericSku,
      nombre: nombre?.trim().isNotEmpty == true
          ? nombre!.trim()
          : 'Varios / Precio libre',
      marca: '',
      categoria: 'Otros',
      presentaciones: [
        Presentacion(
          id: 'unid',
          skuCode: genericSku,
          name: 'Unitario',
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: 0.0)],
        ),
      ],
    );
    return ItemCarrito(
      producto: genericProduct,
      presentacion: genericProduct.presentaciones.first,
      cantidad: 1,
      manualPriceOverride: precio ?? 1.00,
      manualPriceLocked: true,
    );
  }

  /// Convierte un mapa de ítem de pedido web/físico en un [ItemCarrito].
  static ItemCarrito crearItemParaPedido(Map map, int idx) {
    final cant = ((map['cantidad'] as num?)?.toInt()) ?? 1;
    final precio = ((map['precio_unitario'] as num?)?.toDouble()) ??
        (((map['subtotal'] as num?)?.toDouble() ?? 0.0) /
            (cant > 0 ? cant : 1));
    final nom = (map['nombre'] ?? map['name'] ?? 'Producto').toString();
    final rawId = (map['producto_id'] ?? map['id'])?.toString().trim();
    final rawSku = map['sku']?.toString().trim();
    final idFinal = (rawId != null && rawId.isNotEmpty)
        ? rawId
        : 'WEB-${DateTime.now().millisecondsSinceEpoch % 10000}-$idx';
    final sku = (rawSku != null && rawSku.isNotEmpty) ? rawSku : idFinal;
    final prod = Producto(
      id: idFinal,
      skuCode: sku,
      nombre: nom,
      marca: '',
      categoria: 'Pedido Web',
      presentaciones: [
        Presentacion(
          id: 'unid',
          skuCode: sku,
          name: 'Unitario',
          conversionFactor: 1,
          prices: [PuntoPrecio(type: 'NORMAL', amount: precio)],
        ),
      ],
    );
    return ItemCarrito(
      producto: prod,
      presentacion: prod.presentaciones.first,
      cantidad: cant,
      manualPriceOverride: precio,
      manualPriceLocked: true,
    );
  }

  /// Busca la presentación asociada al tipo de precio (`NORMAL`, `WHOLESALE`, `SPECIAL`).
  static Presentacion? findPresentationByTipo(Producto p, String tipo) {
    if (p.presentaciones.isEmpty) return null;
    if (tipo == 'NORMAL') {
      return p.presentaciones.firstWhere(
        (x) => x.id == 'unid',
        orElse: () => p.presentaciones.first,
      );
    }
    if (tipo == 'WHOLESALE') {
      return p.presentaciones.firstWhere(
        (x) => x.id == 'mayo',
        orElse: () => p.presentaciones.first,
      );
    }
    if (tipo == 'SPECIAL') {
      return p.presentaciones.firstWhere(
        (x) => x.id == 'espe',
        orElse: () => p.presentaciones.first,
      );
    }
    return p.presentaciones.first;
  }

  /// Regla de volumen dinámica por presentaciones:
  /// evalúa sobre UNIDAD si una presentación con factor > 1 mejora el total.
  static void aplicarReglaVolumen(List<ItemCarrito> items, int index) {
    if (index < 0 || index >= items.length) return;
    final item = items[index];
    if (item.manualPriceLocked || item.presentacion.id != 'unid') return;

    final basePrice = item.presentacion.getPriceByType('NORMAL');
    var bestTotal = basePrice * item.cantidad;

    for (final p in item.producto.presentaciones) {
      if (p.id == 'unid' || p.conversionFactor <= 1) continue;
      final packPrice = p.getPriceByType('NORMAL');
      if (packPrice <= 0) continue;
      final factor = p.conversionFactor.round();
      if (factor <= 1 || item.cantidad < factor) continue;

      final packs = item.cantidad ~/ factor;
      final remainder = item.cantidad % factor;
      final candidateTotal = (packs * packPrice) + (remainder * basePrice);
      if (candidateTotal < bestTotal) {
        bestTotal = candidateTotal;
      }
    }

    final autoUnitPrice = bestTotal / item.cantidad;
    if ((autoUnitPrice - basePrice).abs() < 0.0001) {
      item.setAutoPriceOverride(null);
    } else {
      item.setAutoPriceOverride(autoUnitPrice);
    }
  }

  /// Registra un evento de auditoría de caja en SQLite local.
  static Future<void> logAudit(String accion, {String? detalle}) async {
    final usuario = ServicioSesion().perfil?.alias ?? 'N/A';
    await ServicioDbLocal.logAudit(
      accion: accion,
      usuario: usuario,
      detalle: detalle,
    );
  }

  /// Carga los ítems de un [Pedido] en [items], agregando un genérico si
  /// no trae detalle pero sí total estimado.
  static void cargarItemsDesdePedido(List<ItemCarrito> items, Pedido pedido) {
    items.clear();
    for (var i = 0; i < pedido.items.length; i++) {
      items.add(crearItemParaPedido(pedido.items[i], i));
    }
    if (items.isEmpty && (pedido.totalEstimado ?? 0) > 0) {
      items.insert(
        0,
        crearItemGenerico(
          nombre: 'Pedido ${pedido.codigoDisplay} - ${pedido.clienteNombre}',
          precio: pedido.totalEstimado ?? 0.0,
        ),
      );
    }
  }

  /// Aplica cambio de cantidad o elimina el ítem auditando la eliminación.
  static void aplicarDeltaCantidad(List<ItemCarrito> items, int index, int delta) {
    final nueva = items[index].cantidad + delta;
    if (nueva > 0) {
      items[index].cantidad = nueva;
      aplicarReglaVolumen(items, index);
    } else {
      final removed = items.removeAt(index);
      unawaited(logAudit('ELIMINAR_ITEM',
          detalle: '${removed.producto.nombre} x${removed.cantidad}'));
    }
  }

  /// Cambia la presentación del ítem según el tipo de precio solicitado.
  static bool cambiarTipoPrecio(List<ItemCarrito> items, int index, String tipo) {
    if (index < 0 || index >= items.length) return false;
    final item = items[index];
    final target = findPresentationByTipo(item.producto, tipo);
    if (target == null) return false;
    items[index] = ItemCarrito(
      producto: item.producto,
      presentacion: target,
      cantidad: item.cantidad,
      manualPriceOverride: item.manualPriceOverride,
      manualPriceLocked: item.manualPriceLocked,
      despachado: item.despachado,
      addedAt: item.addedAt,
      afectacionIgv: item.afectacionIgv,
    );
    return true;
  }

  /// Actualiza nombre y precio manual de un ítem genérico del carrito.
  static bool editarItemGenerico(
    List<ItemCarrito> items,
    int index,
    String nuevoNombre,
    double nuevoPrecio,
  ) {
    if (index < 0 || index >= items.length) return false;
    final item = items[index];
    items[index] = ItemCarrito(
      producto: item.producto.copyWith(nombre: nuevoNombre),
      presentacion: item.presentacion,
      cantidad: item.cantidad,
      manualPriceOverride: nuevoPrecio,
      manualPriceLocked: true,
    );
    return true;
  }
}
