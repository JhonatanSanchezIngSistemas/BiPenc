class Perfil {
  final String id;
  final String nombre;
  final String apellido;
  final String alias;
  final String rol;
  final String estado;
  final String? deviceId;
  final String? avatarUrl;
  final String? dni;
  final DateTime? fechaNacimiento;
  final String? telefono;
  final bool perfilCompletado;
  final bool puedeAnular;
  final bool requiereCambioPassword;

  const Perfil({
    required this.id,
    required this.nombre,
    this.apellido = '',
    this.alias = '',
    this.rol = 'VENTAS',
    this.estado = 'ACTIVO',
    this.deviceId,
    this.avatarUrl,
    this.dni,
    this.fechaNacimiento,
    this.telefono,
    this.perfilCompletado = false,
    this.puedeAnular = false,
    this.requiereCambioPassword = false,
  });

  factory Perfil.fromMap(Map<String, dynamic> map) {
    final rawFn = map['fecha_nacimiento']?.toString();
    return Perfil(
      id: (map['id'] ?? '').toString(),
      nombre: (map['nombre'] ?? '').toString(),
      apellido: (map['apellido'] ?? '').toString(),
      alias: (map['alias'] ?? '').toString(),
      rol: (map['rol'] ?? 'VENTAS').toString(),
      estado: (map['estado'] ?? 'ACTIVO').toString(),
      deviceId: map['device_id']?.toString(),
      avatarUrl: (map['foto_url'] ?? map['avatar_url'])?.toString(),
      dni: map['dni']?.toString(),
      fechaNacimiento: rawFn != null ? DateTime.tryParse(rawFn) : null,
      telefono: map['telefono']?.toString(),
      perfilCompletado: map['perfil_completado'] == true,
      puedeAnular: map['puede_anular'] == true,
      requiereCambioPassword: map['requiere_cambio_password'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'apellido': apellido,
        'alias': alias,
        'rol': rol,
        'estado': estado,
        'device_id': deviceId,
        'foto_url': avatarUrl,
        'dni': dni,
        'fecha_nacimiento': fechaNacimiento?.toIso8601String().split('T').first,
        'telefono': telefono,
        'perfil_completado': perfilCompletado,
        'puede_anular': puedeAnular,
        'requiere_cambio_password': requiereCambioPassword,
      };

  String get nombreCompleto =>
      '$nombre${apellido.isNotEmpty ? ' $apellido' : ''}';
}

