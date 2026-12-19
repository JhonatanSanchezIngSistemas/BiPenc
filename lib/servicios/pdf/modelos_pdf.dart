import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/pdf/formateador_pdf.dart';
import 'package:bipenc/servicios/pdf/tema_pdf.dart';

/// Parámetros de entrada para generar un comprobante de venta PDF A4.
class DatosComprobantePdf {
  final List<ItemCarrito> items;
  final double total;
  final String vendedor;
  final String correlativo;
  final String? ventaId;
  final String? cliente;
  final String? dniRuc;
  final String tipo;
  final String? metodoPago;
  final double tasaIgv;
  final double? subtotalSinIgv;
  final double? igvValue;
  final String? qrData;
  final String? hashCpb;
  final double? montoRecibido;
  final double? vuelto;
  final PdfPageFormat pageFormat;
  final DateTime? fechaEmision;
  final String? estadoSunat;
  final double? opExonerada;
  final double? opInafecta;
  final String? direccionCliente;
  final Map<String, dynamic>? empresaConfigOverride;
  final ConfiguracionNegocio? configNegocio;

  /// Crea una instancia inmutable con los datos del comprobante a renderizar.
  const DatosComprobantePdf({
    required this.items,
    required this.total,
    required this.vendedor,
    required this.correlativo,
    this.ventaId,
    this.cliente,
    this.dniRuc,
    this.tipo = 'BOLETA ELECTRÓNICA',
    this.metodoPago,
    this.tasaIgv = 0.18,
    this.subtotalSinIgv,
    this.igvValue,
    this.qrData,
    this.hashCpb,
    this.montoRecibido,
    this.vuelto,
    this.pageFormat = PdfPageFormat.a4,
    this.fechaEmision,
    this.estadoSunat,
    this.opExonerada,
    this.opInafecta,
    this.direccionCliente,
    this.empresaConfigOverride,
    this.configNegocio,
  });
}

/// Fila normalizada para renderizar en la tabla de ítems del PDF A4.
class FilaItemPdf {
  final int cant;
  final String unidad;
  final String nombre;
  final String sku;
  final double valorUnitario;
  final double precioUnitario;
  final double importe;

  /// Crea una fila de detalle lista para impresión en tabla.
  const FilaItemPdf({
    required this.cant,
    required this.unidad,
    required this.nombre,
    required this.sku,
    required this.valorUnitario,
    required this.precioUnitario,
    required this.importe,
  });
}

/// Desglose fiscal consolidado para el bloque de totales del comprobante.
class TotalesFiscalPdf {
  final double opGravada;
  final double opExonerada;
  final double opInafecta;
  final double igv;
  final double total;

  /// Crea un resumen fiscal con montos redondeados.
  const TotalesFiscalPdf({
    required this.opGravada,
    required this.opExonerada,
    required this.opInafecta,
    required this.igv,
    required this.total,
  });

  /// Calcula operaciones gravadas, exoneradas, inafectas, IGV y total.
  factory TotalesFiscalPdf.calcular({
    required List<ItemCarrito> items,
    required double total,
    required double tasaIgv,
    double? subtotalSinIgv,
    double? igvValue,
    double? opExonerada,
    double? opInafecta,
  }) {
    final exo = opExonerada ?? _sumarPorAfectacion(items, '20');
    final ina = opInafecta ?? _sumarPorAfectacion(items, '30');
    final baseTotalGravada =
        (total - exo - ina).clamp(0.0, double.infinity).toDouble();
    final desglose = CalculadorFiscal.desglosar(baseTotalGravada, tasa: tasaIgv);

    return TotalesFiscalPdf(
      opGravada: CalculadorFiscal.redondear(
        subtotalSinIgv ?? desglose.operacionGravada,
      ),
      opExonerada: CalculadorFiscal.redondear(exo),
      opInafecta: CalculadorFiscal.redondear(ina),
      igv: CalculadorFiscal.redondear(igvValue ?? desglose.igv),
      total: CalculadorFiscal.redondear(total),
    );
  }

  static double _sumarPorAfectacion(List<ItemCarrito> items, String codigo) {
    return items
        .where((i) => i.afectacionIgv == codigo)
        .fold<double>(0.0, (s, i) => s + i.subtotal);
  }
}

/// Estilo y etiqueta visual del badge de estado tributario SUNAT.
class BadgeEstadoPdf {
  final String etiqueta;
  final PdfColor textColor;
  final PdfColor bgColor;

  /// Crea un badge de estado con etiqueta y colores de contraste.
  const BadgeEstadoPdf(this.etiqueta, this.textColor, this.bgColor);

  static const BadgeEstadoPdf _aceptado = BadgeEstadoPdf(
    'ACEPTADO POR SUNAT',
    TemaPdf.badgeAceptadoText,
    TemaPdf.badgeAceptadoBg,
  );
  static const BadgeEstadoPdf _pendiente = BadgeEstadoPdf(
    'PENDIENTE SUNAT',
    TemaPdf.badgePendienteText,
    TemaPdf.badgePendienteBg,
  );
  static const BadgeEstadoPdf _anulado = BadgeEstadoPdf(
    'ANULADO',
    TemaPdf.badgeAnuladoText,
    TemaPdf.badgeAnuladoBg,
  );
  static const BadgeEstadoPdf _interno = BadgeEstadoPdf(
    'CONTROL INTERNO',
    TemaPdf.badgeInternoText,
    TemaPdf.badgeInternoBg,
  );

  /// Resuelve el badge correspondiente según el estado SUNAT y tipo de documento.
  static BadgeEstadoPdf resolve({
    required String? estadoSunat,
    required bool esNotaVenta,
    required String? hashCpb,
  }) {
    final norm = (estadoSunat ?? '').trim().toUpperCase();
    if (norm.contains('ANULAD') || norm.contains('BAJA')) return _anulado;
    if (norm.contains('ACEPTAD') || norm.contains('ENVIAD')) return _aceptado;
    if (norm.contains('PENDIENT') || norm.contains('RECHAZ')) return _pendiente;
    if (esNotaVenta) return _interno;
    return (hashCpb != null && hashCpb.trim().isNotEmpty)
        ? _aceptado
        : _pendiente;
  }
}

/// Metadatos resueltos del comprobante para encabezado, QR y pie legal.
class DocMetaPdf {
  final bool esNotaVenta;
  final bool esFactura;
  final String codigoTipoSunat;
  final String tituloOficial;
  final String correlativoFormateado;
  final DateTime fechaPeru;
  final String fechaFormateada;
  final String pieLegal;
  final BadgeEstadoPdf badge;

  /// Crea los metadatos resueltos de un comprobante.
  const DocMetaPdf({
    required this.esNotaVenta,
    required this.esFactura,
    required this.codigoTipoSunat,
    required this.tituloOficial,
    required this.correlativoFormateado,
    required this.fechaPeru,
    required this.fechaFormateada,
    required this.pieLegal,
    required this.badge,
  });

  /// Construye los metadatos tributarios y temporales en hora local de Perú.
  factory DocMetaPdf.resolve({
    required String tipo,
    required String correlativo,
    required DateTime? fechaEmision,
    required String? estadoSunat,
    required String? hashCpb,
  }) {
    final upper = tipo.toUpperCase();
    final esNota = upper.contains('NOTA') || upper.contains('TICKET');
    final esFact = !esNota && upper.contains('FACTURA');
    final rawFecha = fechaEmision ?? DateTime.now();
    final fechaPeru = rawFecha.isUtc
        ? rawFecha.subtract(const Duration(hours: 5))
        : rawFecha;

    return DocMetaPdf(
      esNotaVenta: esNota,
      esFactura: esFact,
      codigoTipoSunat: esFact ? '01' : '03',
      tituloOficial: _resolverTitulo(esNota: esNota, esFact: esFact),
      correlativoFormateado: FormateadorPdf.formatearCorrelativo(correlativo),
      fechaPeru: fechaPeru,
      fechaFormateada: DateFormat('dd/MM/yyyy HH:mm').format(fechaPeru),
      pieLegal: _resolverPieLegal(esNota: esNota, esFact: esFact),
      badge: BadgeEstadoPdf.resolve(
        estadoSunat: estadoSunat,
        esNotaVenta: esNota,
        hashCpb: hashCpb,
      ),
    );
  }

  static String _resolverTitulo({
    required bool esNota,
    required bool esFact,
  }) {
    if (esNota) return 'NOTA DE VENTA';
    return esFact ? 'FACTURA ELECTRÓNICA' : 'BOLETA DE VENTA ELECTRÓNICA';
  }

  static String _resolverPieLegal({
    required bool esNota,
    required bool esFact,
  }) {
    if (esNota) {
      return 'Nota de Venta - Documento de control interno sin validez tributaria.';
    }
    return esFact
        ? 'Representación impresa de la Factura Electrónica.'
        : 'Representación impresa de la Boleta de Venta Electrónica.';
  }
}

/// Datos del emisor resueltos a partir de configuración local o por defecto.
class EmpresaPdf {
  final String? logoUrl;
  final String ruc;
  final String razonSocial;
  final String direccion;
  final String telefono;
  final String footerText;
  final String terminosPdf;

  /// Crea una instancia de datos de empresa para cabecera y pie del PDF.
  const EmpresaPdf({
    this.logoUrl,
    required this.ruc,
    required this.razonSocial,
    required this.direccion,
    required this.telefono,
    required this.footerText,
    required this.terminosPdf,
  });

  /// Resuelve los datos de empresa combinando mapa y configuración local.
  factory EmpresaPdf.fromMap(
    Map<String, dynamic>? m,
    ConfiguracionNegocio? cfg,
  ) {
    final def = cfg ?? ConfiguracionNegocio.defaultConfig();
    final rawFooter =
        (m?['footer_text'] ?? m?['ticket_footer'])?.toString().trim();
    final rawTerminos =
        (m?['terminos_pdf'] ?? m?['pdf_terminos'])?.toString().trim();

    return EmpresaPdf(
      logoUrl: m?['logo_url']?.toString(),
      ruc: _valorONull(m?['ruc']) ?? def.ruc,
      razonSocial: _resolverRazonSocial(m, cfg),
      direccion: _valorONull(m?['direccion']) ?? def.direccion,
      telefono: _valorONull(m?['telefono']) ?? def.telefono,
      footerText: (rawFooter != null && rawFooter.isNotEmpty)
          ? rawFooter
          : '${def.mensajeDespedida} - BiPenc POS',
      terminosPdf: rawTerminos ?? '',
    );
  }

  static String _resolverRazonSocial(
    Map<String, dynamic>? m,
    ConfiguracionNegocio? cfg,
  ) {
    final rawRazon = _valorONull(m?['razon_social']);
    if (rawRazon != null) return rawRazon;
    final cfgNombre = cfg?.nombre.trim();
    if (cfgNombre != null && cfgNombre.isNotEmpty) return cfgNombre;
    return TemaPdf.defaultRazonSocial;
  }

  static String? _valorONull(dynamic raw) {
    final texto = raw?.toString().trim();
    return (texto != null && texto.isNotEmpty) ? texto : null;
  }
}
