/// Excepción tipada para errores controlados del módulo Asistente IA.
class ExcepcionAsistenteIa implements Exception {
  /// Crea una excepción con un [mensaje] claro para mostrar al usuario.
  const ExcepcionAsistenteIa(this.mensaje, {this.codigo});

  final String mensaje;
  final int? codigo;

  @override
  String toString() => mensaje;
}

/// Vista segura de un producto devuelto por el asistente IA (sin costos).
class ProductoIa {
  const ProductoIa({
    required this.id,
    required this.nombre,
    required this.precio,
    required this.stockActual,
    required this.disponible,
    this.sku,
    this.precioDocena,
    this.categoria,
    this.material,
  });

  final int id;
  final String? sku;
  final String nombre;
  final double precio;
  final double? precioDocena;
  final int stockActual;
  final String? categoria;
  final String? material;
  final bool disponible;

  /// Construye un [ProductoIa] desde el JSON retornado por Supabase.
  factory ProductoIa.fromJson(Map<String, dynamic> json) {
    return ProductoIa(
      id: (json['id'] as num).toInt(),
      sku: json['sku'] as String?,
      nombre: (json['nombre'] ?? '').toString(),
      precio: (json['precio'] as num?)?.toDouble() ?? 0,
      precioDocena: (json['precio_docena'] as num?)?.toDouble(),
      stockActual: (json['stock_actual'] as num?)?.toInt() ?? 0,
      categoria: json['categoria'] as String?,
      material: json['material'] as String?,
      disponible: json['disponible'] == true,
    );
  }

  /// Mapa compacto de valores actuales para guardar en `solicitudes_ia`.
  Map<String, dynamic> toSnapshotJson() => {
    'nombre': nombre,
    'precio': precio,
    'precio_docena': precioDocena,
    'stock_actual': stockActual,
    'categoria': categoria,
    'material': material,
    'disponible': disponible,
  };
}

/// Propuesta estructurada de cambio o escalamiento hacia Admin (Jhonatan).
class PropuestaCambioIa {
  const PropuestaCambioIa({
    required this.accion,
    required this.motivo,
    required this.datosPropuestos,
    this.productoId,
  });

  final int? productoId;
  final String accion;
  final Map<String, dynamic> datosPropuestos;
  final String motivo;

  /// Construye una [PropuestaCambioIa] desde el JSON de la Edge Function.
  factory PropuestaCambioIa.fromJson(Map<String, dynamic> json) {
    final rawDatos = json['datos_propuestos'];
    return PropuestaCambioIa(
      productoId: (json['producto_id'] as num?)?.toInt(),
      accion: (json['accion'] ?? 'escalar_duda').toString(),
      datosPropuestos: rawDatos is Map
          ? Map<String, dynamic>.from(rawDatos)
          : const {},
      motivo: (json['motivo'] ?? '').toString(),
    );
  }
}

/// Respuesta completa del backend `asistente-ia`.
class RespuestaAsistenteIa {
  const RespuestaAsistenteIa({
    required this.proveedor,
    required this.respuesta,
    required this.productos,
    this.propuestaCambio,
  });

  final String proveedor;
  final String respuesta;
  final List<ProductoIa> productos;
  final PropuestaCambioIa? propuestaCambio;

  /// Construye una [RespuestaAsistenteIa] desde la respuesta HTTP.
  factory RespuestaAsistenteIa.fromJson(Map<String, dynamic> json) {
    final rawProds = json['productos'];
    final rawPropuesta = json['propuesta_cambio'];
    return RespuestaAsistenteIa(
      proveedor: (json['proveedor'] ?? 'desconocido').toString(),
      respuesta: (json['respuesta'] ?? '').toString(),
      productos: rawProds is List
          ? rawProds
              .whereType<Map>()
              .map((m) => ProductoIa.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : const [],
      propuestaCambio: rawPropuesta is Map
          ? PropuestaCambioIa.fromJson(Map<String, dynamic>.from(rawPropuesta))
          : null,
    );
  }
}

/// Registro persistido en la tabla `public.solicitudes_ia`.
class SolicitudIa {
  const SolicitudIa({
    required this.id,
    required this.mensajeUsuario,
    required this.accion,
    required this.datosActuales,
    required this.datosPropuestos,
    required this.estado,
    required this.createdAt,
    this.usuarioNombre,
    this.productoId,
    this.motivo,
  });

  final String id;
  final String? usuarioNombre;
  final String mensajeUsuario;
  final int? productoId;
  final String accion;
  final Map<String, dynamic> datosActuales;
  final Map<String, dynamic> datosPropuestos;
  final String? motivo;
  final String estado;
  final DateTime createdAt;

  /// Construye una [SolicitudIa] desde una fila de Supabase.
  factory SolicitudIa.fromJson(Map<String, dynamic> json) {
    return SolicitudIa(
      id: (json['id'] ?? '').toString(),
      usuarioNombre: json['usuario_nombre'] as String?,
      mensajeUsuario: (json['mensaje_usuario'] ?? '').toString(),
      productoId: (json['producto_id'] as num?)?.toInt(),
      accion: (json['accion'] ?? 'escalar_duda').toString(),
      datosActuales: json['datos_actuales'] is Map
          ? Map<String, dynamic>.from(json['datos_actuales'] as Map)
          : const {},
      datosPropuestos: json['datos_propuestos'] is Map
          ? Map<String, dynamic>.from(json['datos_propuestos'] as Map)
          : const {},
      motivo: json['motivo'] as String?,
      estado: (json['estado'] ?? 'pendiente').toString(),
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}
