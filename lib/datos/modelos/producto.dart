import 'presentacion.dart';
import 'package:bipenc/base/constantes/ids_presentacion.dart';

/// Producto o artículo en el inventario
/// Estructura senior que soporta múltiples presentaciones y variantes
class Producto {
  final String id;
  final String skuCode;
  final String nombre;
  final String marca;
  final String categoria;
  final String? descripcion;
  final List<Presentacion> presentaciones;
  final String? imagenPath;
  final String estado; // 'ACTIVO', 'DESCONTINUADO'
  final String? creadoPor;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final double? precioPropuesto;
  final bool isActive;
  final DateTime? lastSyncTimestamp;
  final int localVersion;
  final String? syncHash;
  final String stockStatus; // 'DISPONIBLE', 'BAJOSTOCK', 'AGOTADO'
  final String? pisoAlmacen; // ej. 'Piso 3', 'Piso 1 - Tienda'
  final String? cajaContenedor; // ej. 'Caja #12', 'Caja #04'
  final String? campanaTemporada; // ej. 'Halloween', 'Navidad', 'Escolar'
  final int stockActual; // Conteo de unidades físicas

  Producto({
    required this.id,
    required this.skuCode,
    required this.nombre,
    this.marca = '',
    this.categoria = '',
    this.descripcion,
    this.presentaciones = const [],
    this.imagenPath,
    this.estado = 'ACTIVO',
    this.creadoPor,
    this.createdAt,
    this.updatedAt,
    this.precioPropuesto,
    this.isActive = true,
    this.lastSyncTimestamp,
    this.localVersion = 0,
    this.syncHash,
    this.stockStatus = 'DISPONIBLE',
    this.pisoAlmacen,
    this.cajaContenedor,
    this.campanaTemporada,
    this.stockActual = 0,
  });

  /// Factory from JSON/Supabase
  factory Producto.fromJson(Map<String, dynamic> json) {
    return Producto(
      id: json['id'] ?? '',
      skuCode: json['sku_code'] ?? json['skuCode'] ?? '',
      nombre: json['name'] ?? json['nombre'] ?? '',
      marca: json['brand'] ?? json['marca'] ?? '',
      categoria: json['category'] ?? json['categoria'] ?? '',
      descripcion: json['description'] ?? json['descripcion'],
      presentaciones: json['presentations'] != null
          ? (json['presentations'] as List)
              .map((p) => Presentacion.fromJson(p))
              .toList()
          : [],
      imagenPath: json['image_url'],
      estado: json['state'] ?? 'ACTIVO',
      creadoPor: json['created_by'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : null,
      precioPropuesto: json['proposed_price']?.toDouble(),
      isActive: json['is_active'] ?? true,
      lastSyncTimestamp: json['last_sync_timestamp'] != null
          ? DateTime.parse(json['last_sync_timestamp'])
          : null,
      localVersion: json['local_version'] ?? 0,
      syncHash: json['sync_hash'],
      stockStatus: json['stock_status'] ?? 'DISPONIBLE',
      pisoAlmacen: json['piso_almacen']?.toString(),
      cajaContenedor: json['caja_contenedor']?.toString(),
      campanaTemporada: json['campana_temporada']?.toString(),
      stockActual: (json['stock_actual'] as num?)?.toInt() ?? 0,
    );
  }

  /// Convert to Map for Supabase
  Map<String, dynamic> toJson() => {
        'id': id,
        'sku_code': skuCode,
        'name': nombre,
        'brand': marca,
        'category': categoria,
        'description': descripcion,
        'presentations': presentaciones.map((p) => p.toJson()).toList(),
        'image_url': imagenPath,
        'state': estado,
        'created_by': creadoPor,
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
        'proposed_price': precioPropuesto,
        'is_active': isActive,
        'last_sync_timestamp': lastSyncTimestamp?.toIso8601String(),
        'local_version': localVersion,
        'sync_hash': syncHash,
        'stock_status': stockStatus,
        if (pisoAlmacen != null) 'piso_almacen': pisoAlmacen,
        if (cajaContenedor != null) 'caja_contenedor': cajaContenedor,
        if (campanaTemporada != null) 'campana_temporada': campanaTemporada,
        'stock_actual': stockActual,
      };

  Producto copyWith({
    String? id,
    String? skuCode,
    String? nombre,
    String? marca,
    String? categoria,
    String? descripcion,
    List<Presentacion>? presentaciones,
    String? imagenPath,
    String? estado,
    String? creadoPor,
    DateTime? createdAt,
    DateTime? updatedAt,
    double? precioPropuesto,
    bool? isActive,
    DateTime? lastSyncTimestamp,
    int? localVersion,
    String? syncHash,
    String? stockStatus,
    String? pisoAlmacen,
    String? cajaContenedor,
    String? campanaTemporada,
    int? stockActual,
  }) {
    return Producto(
      id: id ?? this.id,
      skuCode: skuCode ?? this.skuCode,
      nombre: nombre ?? this.nombre,
      marca: marca ?? this.marca,
      categoria: categoria ?? this.categoria,
      descripcion: descripcion ?? this.descripcion,
      presentaciones: presentaciones ?? this.presentaciones,
      imagenPath: imagenPath ?? this.imagenPath,
      estado: estado ?? this.estado,
      creadoPor: creadoPor ?? this.creadoPor,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      precioPropuesto: precioPropuesto ?? this.precioPropuesto,
      isActive: isActive ?? this.isActive,
      lastSyncTimestamp: lastSyncTimestamp ?? this.lastSyncTimestamp,
      localVersion: localVersion ?? this.localVersion,
      syncHash: syncHash ?? this.syncHash,
      stockStatus: stockStatus ?? this.stockStatus,
      pisoAlmacen: pisoAlmacen ?? this.pisoAlmacen,
      cajaContenedor: cajaContenedor ?? this.cajaContenedor,
      campanaTemporada: campanaTemporada ?? this.campanaTemporada,
      stockActual: stockActual ?? this.stockActual,
    );
  }

  /// Texto legible de la ubicación física en tienda y almacén
  String get ubicacionDisplay {
    final partes = <String>[];
    if (pisoAlmacen != null && pisoAlmacen!.trim().isNotEmpty) {
      partes.add(pisoAlmacen!.trim());
    }
    if (cajaContenedor != null && cajaContenedor!.trim().isNotEmpty) {
      partes.add(cajaContenedor!.trim());
    }
    if (campanaTemporada != null && campanaTemporada!.trim().isNotEmpty) {
      partes.add('[${campanaTemporada!.trim()}]');
    }
    return partes.isEmpty ? 'Sin ubicación asignada' : partes.join(' > ');
  }

  // Helpers para lógica de precio
  double _precioPorTipo(String type) {
    if (presentaciones.isEmpty) return 0.0;
    for (final p in presentaciones) {
      for (final price in p.prices) {
        if (price.type == type) return price.amount;
      }
    }
    if (type == 'WHOLESALE') {
      final presMayorista = presentaciones.firstWhere(
        (p) => p.id == IdsPresentacion.mayorista,
        orElse: () => presentaciones.first,
      );
      return presMayorista.getPriceByType('NORMAL');
    }
    if (type == 'SPECIAL') {
      final presEspecial = presentaciones.firstWhere(
        (p) => p.id == IdsPresentacion.especial,
        orElse: () => presentaciones.first,
      );
      return presEspecial.getPriceByType('NORMAL');
    }
    return presentaciones.first.getPriceByType('NORMAL');
  }

  double get precioBase => _precioPorTipo('NORMAL');
  double get precioMayorista => _precioPorTipo('WHOLESALE');
  double get precioEspecial => _precioPorTipo('SPECIAL');

  double getPrecioPresentacion(String presentationId,
      [String priceType = 'NORMAL']) {
    if (presentaciones.isEmpty) return 0.0;
    final p = presentaciones.firstWhere(
      (e) => e.id == presentationId,
      orElse: () => presentaciones.first,
    );
    return p.getPriceByType(priceType);
  }

  /// Soft delete - marca como inactivo
  Producto softDelete() {
    return copyWith(isActive: false, estado: 'DESCONTINUADO');
  }

  @override
  String toString() => 'Producto($skuCode: $nombre)';
}

/// Item en el carrito de compras - incluye override de precio
class ItemCarrito {
  final Producto producto;
  final Presentacion presentacion;
  int cantidad;
  double?
      manualPriceOverride; // Permite override del precio por decisión del vendedor
  bool manualPriceLocked; // true si el usuario editó manualmente el precio
  bool despachado;
  final DateTime? addedAt;
  final String
      afectacionIgv; // SUNAT Catálogo 07: 10=Gravado, 20=Exonerado, 30=Inafecto

  ItemCarrito({
    required this.producto,
    required this.presentacion,
    this.cantidad = 1,
    this.manualPriceOverride,
    this.manualPriceLocked = false,
    this.despachado = false,
    this.addedAt,
    this.afectacionIgv = '10',
  });

  /// Precio actual (override si existe, sino del precio normal)
  double get precioActual =>
      manualPriceOverride ?? presentacion.getPriceByType('NORMAL');

  /// Subtotal del item
  double get subtotal => precioActual * cantidad;

  /// Unidades totales convertidas a base
  int get unidadesTotales => (cantidad * presentacion.conversionFactor).toInt();

  /// Label del tipo de precio actual
  String get etiquetaPrecio {
    if (manualPriceOverride != null) return 'OVERRIDE';
    String priceType = presentacion.prices.isNotEmpty
        ? presentacion.prices.first.type
        : 'NORMAL';
    return priceType;
  }

  /// Toggle entre precios disponibles (normal <-> mayorista)
  void togglePriceType([String? targetType]) {
    if (presentacion.prices.isEmpty) return;

    if (targetType != null) {
      manualPriceOverride = null; // Clear override when switching types
      // Validation: targetType must exist in prices
      if (presentacion.prices.any((p) => p.type == targetType)) {
        presentacion.getPriceByType(targetType);
      }
    } else {
      manualPriceOverride = null; // Clear on toggle
    }
  }

  /// Set manual price override
  void setPriceOverride(double newPrice) {
    manualPriceOverride = newPrice;
    manualPriceLocked = true;
  }

  /// Set de precio automático (no bloquea futuras reglas de volumen)
  void setAutoPriceOverride(double? newPrice) {
    manualPriceOverride = newPrice;
    manualPriceLocked = false;
  }

  /// Clear manual override
  void clearPriceOverride() {
    manualPriceOverride = null;
    manualPriceLocked = false;
  }

  /// Serializable para persistencia/transmisión
  Map<String, dynamic> toJson() => {
        'producto_id': producto.id,
        'producto_nombre': producto.nombre,
        'presentacion_id': presentacion.id,
        'presentacion_nombre': presentacion.name,
        'conversion_factor': presentacion.conversionFactor,
        'cantidad': cantidad,
        'precio_normal': presentacion.getPriceByType('NORMAL'),
        'precio_override': manualPriceOverride,
        'precio_lock_manual': manualPriceLocked,
        'subtotal': subtotal,
        'despachado': despachado,
        'added_at': addedAt?.toIso8601String(),
        'afectacion_igv': afectacionIgv,
      };

  static double _parseConversionFactor(Map<String, dynamic> json, int cant) {
    final rawFactor = json['conversion_factor'] ?? json['factor_conversion'];
    if (rawFactor is num && rawFactor.toDouble() > 0) {
      return rawFactor.toDouble();
    }
    if (rawFactor != null) {
      final parsed = double.tryParse(rawFactor.toString());
      if (parsed != null && parsed > 0) return parsed;
    }
    final unidades = json['unidades_totales'];
    if (unidades is num && cant > 0) {
      final derived = unidades.toDouble() / cant;
      if (derived > 0) return derived;
    }
    return 1.0;
  }

  static double _parseDouble(dynamic value, {double fallback = 0.0}) {
    if (value is num) return value.toDouble();
    if (value != null) {
      return double.tryParse(value.toString()) ?? fallback;
    }
    return fallback;
  }

  static double? _parseNullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  /// Factory from stored JSON (requires separate Producto instance)
  factory ItemCarrito.fromJson(Map<String, dynamic> json) {
    final productoNombre = (json['producto_nombre'] ??
            json['nombre'] ??
            json['productoName'] ??
            json['name'] ??
            '')
        .toString()
        .trim();
    final productoId = (json['producto_id'] ??
            json['id'] ??
            json['sku_code'] ??
            json['sku'] ??
            '')
        .toString();
    final presentacionNombre = (json['presentacion_nombre'] ??
            json['presentacion'] ??
            json['presentation_name'] ??
            'Unitario')
        .toString()
        .trim();
    final rawCant = json['cantidad'] ?? 1;
    final cant =
        rawCant is num ? rawCant.toInt() : (int.tryParse('$rawCant') ?? 1);
    final normalPrice = _parseDouble(
      json['precio_normal'] ?? json['precio'] ?? json['price'],
    );
    final conversionFactor = _parseConversionFactor(json, cant);

    final stubProducto = Producto(
      id: productoId,
      skuCode: productoId,
      nombre: productoNombre.isEmpty ? 'PRODUCTO SIN NOMBRE' : productoNombre,
      presentaciones: [],
    );

    final stubPresentacion = Presentacion(
      id: (json['presentacion_id'] ?? 'unid').toString(),
      skuCode: productoId,
      name: presentacionNombre.isEmpty ? 'Unitario' : presentacionNombre,
      conversionFactor: conversionFactor,
      prices: [PuntoPrecio(type: 'NORMAL', amount: normalPrice)],
    );

    return ItemCarrito(
      producto: stubProducto,
      presentacion: stubPresentacion,
      cantidad: cant,
      manualPriceOverride: _parseNullableDouble(json['precio_override']),
      manualPriceLocked: json['precio_lock_manual'] == true,
      despachado: json['despachado'] == true,
      addedAt: json['added_at'] != null
          ? DateTime.tryParse(json['added_at'].toString())
          : null,
      afectacionIgv: (json['afectacion_igv'] ?? '10').toString(),
    );
  }

  /// Factory from stored JSON (requires Producto instance)
  factory ItemCarrito.fromJsonWithProducto(
      Map<String, dynamic> json, Producto producto) {
    return ItemCarrito(
      producto: producto,
      presentacion: producto.presentaciones.isNotEmpty
          ? producto.presentaciones.first
          : Presentacion.unit,
      cantidad: json['cantidad'] ?? 1,
      manualPriceOverride: json['precio_override']?.toDouble(),
      manualPriceLocked: json['precio_lock_manual'] == true,
      despachado: json['despachado'] ?? false,
      addedAt:
          json['added_at'] != null ? DateTime.parse(json['added_at']) : null,
    );
  }

  /// Factory from normalized SQLite table `venta_items`
  factory ItemCarrito.fromLocalMap(Map<String, dynamic> map) {
    final productoId = map['producto_id']?.toString() ?? '';
    final productoNombre = map['producto_nombre']?.toString() ?? 'Producto';
    final sku = map['sku']?.toString() ?? productoId;

    // Crear stub de producto para consistencia.
    // Nota: Si necesitamos marcas/categorías reales, deberíamos buscar el producto en cache.
    // Pero para PDF el nombre y el ID suelen bastar si la tabla está bien poblada.
    final stubProducto = Producto(
      id: productoId,
      skuCode: sku.isNotEmpty ? sku : productoId,
      nombre: productoNombre,
      presentaciones: [],
    );

    final stubPresentacion = Presentacion(
      id: map['presentacion_id']?.toString() ?? 'unid',
      skuCode: sku.isNotEmpty ? sku : productoId,
      name: map['presentacion_nombre']?.toString() ?? 'Unitario',
      conversionFactor: 1.0,
      prices: [
        PuntoPrecio(
            type: 'NORMAL',
            amount: (map['precio_unitario'] as num?)?.toDouble() ?? 0.0)
      ],
    );

    return ItemCarrito(
      producto: stubProducto,
      presentacion: stubPresentacion,
      cantidad: (map['cantidad'] as num?)?.toInt() ?? 1,
      manualPriceOverride: null, // El precio ya está capturado en precio_unitario
      manualPriceLocked: false,
      despachado: (map['despachado'] ?? 0) == 1,
      addedAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
    );
  }

  @override
  String toString() =>
      'ItemCarrito(${producto.nombre} x$cantidad @ \$$precioActual = \$$subtotal)';
}

