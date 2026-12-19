/// Clasificación de comprobantes para el resumen diario de inicio.
enum TipoResumenComprobante {
  /// Comprobante de tipo factura (correlativo iniciado en `F`).
  factura,

  /// Comprobante de tipo boleta.
  boleta,

  /// Nota de venta interna (correlativo iniciado en `NV`).
  notaVenta,
}

/// Totales diarios y serie de 7 días calculados para una fecha objetivo.
class ResumenFechaInicio {
  /// Monto total vendido en la fecha seleccionada.
  final double total;

  /// Cantidad total de ventas en la fecha seleccionada.
  final int cantidad;

  /// Montos diarios acumulados para los últimos 7 días (el índice 6 es la fecha objetivo).
  final List<double> barras7Dias;

  /// Cantidad de facturas emitidas en la fecha objetivo.
  final int facturas;

  /// Cantidad de boletas emitidas en la fecha objetivo.
  final int boletas;

  /// Cantidad de notas de venta emitidas en la fecha objetivo.
  final int notasVenta;

  /// Crea un resumen diario inmutable para la pantalla de inicio.
  const ResumenFechaInicio({
    required this.total,
    required this.cantidad,
    required this.barras7Dias,
    required this.facturas,
    required this.boletas,
    required this.notasVenta,
  });
}

/// Estado agregado de métricas y conectividad mostrado en la pantalla de inicio.
class EstadisticasInicio {
  /// Cantidad de ventas registradas en la fecha seleccionada.
  final int ventasDia;

  /// Suma monetaria de las ventas del día seleccionado.
  final double totalDia;

  /// Totales diarios de la ventana de 7 días.
  final List<double> barras7Dias;

  /// Cantidad de facturas del día seleccionado.
  final int facturasDia;

  /// Cantidad de boletas del día seleccionado.
  final int boletasDia;

  /// Cantidad de notas de venta del día seleccionado.
  final int notasVentaDia;

  /// Cantidad de comprobantes pendientes de aprobación SUNAT (solo admin).
  final int pendientesSunat;

  /// Cantidad de ventas locales pendientes de sincronización.
  final int pendientesSync;

  /// Cantidad de trabajos pendientes en la cola de impresión.
  final int pendientesPrint;

  /// Indica si el dispositivo reporta conectividad de red.
  final bool isOnline;

  /// Indica si la impresora térmica está conectada.
  final bool printerConnected;

  /// Indica si la integración Yape está autorizada.
  final bool yapeActivo;

  /// Crea un estado de estadísticas con valores iniciales seguros.
  const EstadisticasInicio({
    this.ventasDia = 0,
    this.totalDia = 0,
    this.barras7Dias = const [0, 0, 0, 0, 0, 0, 0],
    this.facturasDia = 0,
    this.boletasDia = 0,
    this.notasVentaDia = 0,
    this.pendientesSunat = 0,
    this.pendientesSync = 0,
    this.pendientesPrint = 0,
    this.isOnline = true,
    this.printerConnected = false,
    this.yapeActivo = false,
  });

  /// Devuelve una copia actualizando el estado de red o impresora.
  EstadisticasInicio copyWith({
    bool? isOnline,
    bool? printerConnected,
  }) {
    return EstadisticasInicio(
      ventasDia: ventasDia,
      totalDia: totalDia,
      barras7Dias: barras7Dias,
      facturasDia: facturasDia,
      boletasDia: boletasDia,
      notasVentaDia: notasVentaDia,
      pendientesSunat: pendientesSunat,
      pendientesSync: pendientesSync,
      pendientesPrint: pendientesPrint,
      isOnline: isOnline ?? this.isOnline,
      printerConnected: printerConnected ?? this.printerConnected,
      yapeActivo: yapeActivo,
    );
  }
}

/// Utilidades puras para agrupar ventas y clasificar comprobantes de inicio.
class InicioEstadisticasHelper {
  const InicioEstadisticasHelper._();

  /// Normaliza una fecha eliminando horas, minutos y segundos.
  static DateTime fechaSoloDia(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  /// Calcula totales, serie de 7 días y desglose por tipo para [fechaObjetivo].
  static ResumenFechaInicio calcularResumenPorFecha(
    List<Map<String, dynamic>> ventas,
    DateTime fechaObjetivo,
  ) {
    final dias = List<DateTime>.generate(
      7,
      (i) => fechaObjetivo.subtract(Duration(days: 6 - i)),
    );
    final totales = List<double>.filled(7, 0);
    final conteo = _ConteoComprobantes();

    for (final venta in ventas) {
      _procesarVenta(venta, dias, totales, conteo);
    }

    return ResumenFechaInicio(
      total: totales[6],
      cantidad: conteo.totalObjetivo,
      barras7Dias: totales,
      facturas: conteo.facturas,
      boletas: conteo.boletas,
      notasVenta: conteo.notasVenta,
    );
  }

  /// Extrae la fecha local normalizada desde el campo `creado_at` de [venta].
  static DateTime? extraerDiaVenta(Map<String, dynamic> venta) {
    final rawFecha = venta['creado_at']?.toString();
    if (rawFecha == null || rawFecha.isEmpty) return null;
    final parsed = DateTime.tryParse(rawFecha)?.toLocal();
    return parsed == null ? null : fechaSoloDia(parsed);
  }

  /// Clasifica un [correlativo] en factura, nota de venta o boleta.
  static TipoResumenComprobante clasificarComprobante(String? correlativo) {
    final corrUpper = (correlativo ?? '').trim().toUpperCase();
    if (corrUpper.startsWith('NV')) return TipoResumenComprobante.notaVenta;
    if (corrUpper.startsWith('F')) return TipoResumenComprobante.factura;
    return TipoResumenComprobante.boleta;
  }

  static void _procesarVenta(
    Map<String, dynamic> venta,
    List<DateTime> dias,
    List<double> totales,
    _ConteoComprobantes conteo,
  ) {
    final diaVenta = extraerDiaVenta(venta);
    if (diaVenta == null) return;
    final idx = dias.indexOf(diaVenta);
    if (idx == -1) return;

    totales[idx] += ((venta['total'] ?? 0) as num).toDouble();
    if (idx != 6) return;

    conteo.registrar(clasificarComprobante(venta['correlativo']?.toString()));
  }
}

class _ConteoComprobantes {
  int totalObjetivo = 0;
  int facturas = 0;
  int boletas = 0;
  int notasVenta = 0;

  void registrar(TipoResumenComprobante tipo) {
    totalObjetivo++;
    if (tipo == TipoResumenComprobante.factura) {
      facturas++;
    } else if (tipo == TipoResumenComprobante.notaVenta) {
      notasVenta++;
    } else {
      boletas++;
    }
  }
}
