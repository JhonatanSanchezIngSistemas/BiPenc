class Perfil {
  final String id;
  final String nombre;
  final String apellido;
  final String alias;
  final String rol;
  final String estado;
  final String? deviceId;
  final String? avatarUrl;

  const Perfil({
    required this.id,
    required this.nombre,
    this.apellido = '',
    this.alias = '',
    this.rol = 'VENTAS',
    this.estado = 'ACTIVO',
    this.deviceId,
    this.avatarUrl,
  });

  factory Perfil.fromMap(Map<String, dynamic> map) {
    return Perfil(
      id: (map['id'] ?? '').toString(),
      nombre: (map['nombre'] ?? '').toString(),
      apellido: (map['apellido'] ?? '').toString(),
      alias: (map['alias'] ?? '').toString(),
      rol: (map['rol'] ?? 'VENTAS').toString(),
      estado: (map['estado'] ?? 'ACTIVO').toString(),
      deviceId: map['device_id']?.toString(),
      avatarUrl: (map['foto_url'] ?? map['avatar_url'])?.toString(),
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
      };

  String get nombreCompleto =>
      '$nombre${apellido.isNotEmpty ? ' $apellido' : ''}';
}

