/// Tipo de comprobante de pago electronico segun Catalogo 01 de SUNAT.
enum TipoComprobanteSunat {
  /// Factura Electronica (codigo '01')
  factura('01'),

  /// Boleta de Venta Electronica (codigo '03')
  boleta('03'),

  /// Nota de Credito Electronica (codigo '07')
  notaCredito('07'),

  /// Nota de Debito Electronica (codigo '08')
  notaDebito('08');

  const TipoComprobanteSunat(this.codigo);
  final String codigo;
}

/// Tipo de documento de identidad segun Catalogo 06 de SUNAT.
enum TipoDocumentoIdentidadSunat {
  /// Sin documento / Venta menor a S/. 700
  sinDocumento('0'),

  /// Documento Nacional de Identidad
  dni('1'),

  /// Carnet de Extranjeria
  carnetExtranjeria('4'),

  /// Registro Unico de Contribuyentes
  ruc('6'),

  /// Pasaporte
  pasaporte('7');

  const TipoDocumentoIdentidadSunat(this.codigo);
  final String codigo;

  /// Infiere el tipo segun la longitud del documento.
  static TipoDocumentoIdentidadSunat inferir(String doc) {
    final clean = doc.replaceAll(RegExp(r'\D'), '');
    if (clean.length == 11) return TipoDocumentoIdentidadSunat.ruc;
    if (clean.length == 8) return TipoDocumentoIdentidadSunat.dni;
    return TipoDocumentoIdentidadSunat.sinDocumento;
  }
}

/// Datos del emisor del comprobante fiscal (Empresa).
class EmisorSunat {
  final String ruc;
  final String razonSocial;
  final String direccion;
  final String ubigeo;
  final String departamento;
  final String provincia;
  final String distrito;

  const EmisorSunat({
    required this.ruc,
    required this.razonSocial,
    this.direccion = '',
    this.ubigeo = '150101',
    this.departamento = 'LIMA',
    this.provincia = 'LIMA',
    this.distrito = 'LIMA',
  });
}

/// Datos del cliente o adquirente del comprobante fiscal.
class ClienteSunat {
  final TipoDocumentoIdentidadSunat tipoDocumento;
  final String numeroDocumento;
  final String razonSocial;
  final String? direccion;

  const ClienteSunat({
    required this.tipoDocumento,
    required this.numeroDocumento,
    required this.razonSocial,
    this.direccion,
  });
}

/// Linea de detalle de producto en el comprobante fiscal.
class ItemComprobanteSunat {
  final int numeroItem;
  final String codigoProducto;
  final String descripcion;
  final String unidadMedida;
  final double cantidad;
  final double valorUnitario;
  final double precioUnitario;
  final double igv;
  final double total;

  const ItemComprobanteSunat({
    required this.numeroItem,
    required this.codigoProducto,
    required this.descripcion,
    this.unidadMedida = 'NIU',
    required this.cantidad,
    required this.valorUnitario,
    required this.precioUnitario,
    required this.igv,
    required this.total,
  });
}

/// Modelo canonico de comprobante electronico para SUNAT / OSE.
class ComprobanteElectronico {
  final TipoComprobanteSunat tipoComprobante;
  final String serie;
  final int numero;
  final DateTime fechaEmision;
  final String moneda;
  final EmisorSunat emisor;
  final ClienteSunat cliente;
  final List<ItemComprobanteSunat> items;
  final double operacionGravada;
  final double igv;
  final double total;
  final String? digestValue;

  const ComprobanteElectronico({
    required this.tipoComprobante,
    required this.serie,
    required this.numero,
    required this.fechaEmision,
    this.moneda = 'PEN',
    required this.emisor,
    required this.cliente,
    required this.items,
    required this.operacionGravada,
    required this.igv,
    required this.total,
    this.digestValue,
  });

  /// Identificador completo del comprobante (ej. 'B001-00000123').
  String get idCompleto => '$serie-${numero.toString().padLeft(8, '0')}';
}
