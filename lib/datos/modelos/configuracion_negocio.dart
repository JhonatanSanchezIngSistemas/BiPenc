class ConfiguracionNegocio {
  final String nombre;
  final String ruc;
  final String direccion;
  final String telefono;
  final String mensajeDespedida;
  final String serie;

  ConfiguracionNegocio({
    required this.nombre,
    required this.ruc,
    required this.direccion,
    required this.telefono,
    this.mensajeDespedida = '¡Gracias por su compra!',
    this.serie = 'B001',
  });

  factory ConfiguracionNegocio.defaultConfig() {
    return ConfiguracionNegocio(
      nombre: 'Exclusividades Jean Claudio',
      ruc: '20539028121',
      direccion: 'Calle Alfonso Ugarte Nro. 1338, Chiclayo',
      telefono: '+51 979 657 330',
      mensajeDespedida: 'Gracias por su preferencia',
      serie: 'B001',
    );
  }
}
