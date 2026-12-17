import 'dart:convert';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Columnas estándar de lectura remota para la tabla `productos`.
const String kProductosSelectCols =
    'id, sku, nombre, marca, categoria, presentaciones, imagen_url, estado, '
    'creado_por, descripcion, updated_at, last_sync_timestamp, local_version, '
    'sync_hash, precio_base, precio, precio_mayorista, precio_caja_12, '
    'precio_caja_72, precio_especial, piso_almacen, caja_contenedor, '
    'campana_temporada, stock_actual';

/// Convierte una fila de Supabase `productos` en el modelo de dominio [Producto].
Producto mapRowToProducto(Map<String, dynamic> data) {
  final id = (data['id'] ?? '').toString();
  final sku = (data['sku'] ?? '').toString();
  final presentations = _parsePresentaciones(data, sku);

  return Producto(
    id: id,
    skuCode: sku,
    nombre: (data['nombre'] ?? 'SIN NOMBRE').toString(),
    marca: (data['marca'] ?? 'GENÉRICO').toString(),
    categoria: (data['categoria'] ?? 'General').toString(),
    presentaciones: presentations,
    imagenPath: data['imagen_url']?.toString(),
    estado: (data['estado'] ?? 'PENDIENTE').toString(),
    creadoPor: data['creado_por']?.toString(),
    descripcion: data['descripcion']?.toString(),
    updatedAt: data['updated_at'] != null
        ? DateTime.tryParse(data['updated_at'].toString())
        : null,
    lastSyncTimestamp: data['last_sync_timestamp'] != null
        ? DateTime.tryParse(data['last_sync_timestamp'].toString())
        : null,
    localVersion: data['local_version'] as int? ?? 0,
    syncHash: data['sync_hash']?.toString(),
    pisoAlmacen: data['piso_almacen']?.toString(),
    cajaContenedor: data['caja_contenedor']?.toString(),
    campanaTemporada: data['campana_temporada']?.toString(),
    stockActual: (data['stock_actual'] as num?)?.toInt() ?? 0,
  );
}

List<Presentacion> _parsePresentaciones(Map<String, dynamic> data, String sku) {
  List<Presentacion> presentations = [];
  try {
    final raw = data['presentaciones'];
    if (raw is String) {
      presentations = (jsonDecode(raw) as List)
          .map((i) => Presentacion.fromJson(i))
          .toList();
    } else if (raw is List) {
      presentations = raw
          .map((i) => Presentacion.fromJson(Map<String, dynamic>.from(i)))
          .toList();
    }
  } catch (e) {
    RegistroApp.warning(
      'Error parseando presentaciones para sku=$sku: $e',
      tag: 'SYNC',
    );
  }
  if (presentations.isNotEmpty) return presentations;
  return _buildFallbackPresentaciones(data, sku);
}

List<Presentacion> _buildFallbackPresentaciones(
  Map<String, dynamic> data,
  String sku,
) {
  final rawBase = (data['precio_base'] ?? 0).toDouble();
  final rawPrecio = (data['precio'] ?? 0).toDouble();
  final precioBase = rawBase > 0 ? rawBase : rawPrecio;
  final rawMayo = (data['precio_mayorista'] ?? 0).toDouble();
  final rawDocena = (data['precio_docena'] ?? 0).toDouble();
  final precioMayorista = rawMayo > 0 ? rawMayo : rawDocena;

  return [
    Presentacion(
      id: 'unid',
      skuCode: sku,
      name: 'Unidad',
      conversionFactor: 1,
      barcode: sku,
      prices: [PuntoPrecio(type: 'NORMAL', amount: precioBase)],
    ),
    if (precioMayorista > 0)
      Presentacion(
        id: 'mayo',
        skuCode: '$sku-MAYO',
        name: 'Mayorista',
        conversionFactor: 1,
        prices: [PuntoPrecio(type: 'NORMAL', amount: precioMayorista)],
      ),
    if ((data['precio_caja_12'] ?? 0) > 0)
      Presentacion(
        id: 'c12',
        skuCode: '$sku-C12',
        name: 'Caja x12',
        conversionFactor: 12,
        prices: [
          PuntoPrecio(type: 'NORMAL', amount: (data['precio_caja_12']).toDouble()),
        ],
      ),
    if ((data['precio_caja_72'] ?? 0) > 0)
      Presentacion(
        id: 'c72',
        skuCode: '$sku-C72',
        name: 'Caja x72',
        conversionFactor: 72,
        prices: [
          PuntoPrecio(type: 'NORMAL', amount: (data['precio_caja_72']).toDouble()),
        ],
      ),
    if ((data['precio_especial'] ?? 0) > 0)
      Presentacion(
        id: 'espe',
        skuCode: '$sku-ESPE',
        name: 'Especial',
        conversionFactor: 1,
        prices: [
          PuntoPrecio(type: 'NORMAL', amount: (data['precio_especial']).toDouble()),
        ],
      ),
  ];
}
