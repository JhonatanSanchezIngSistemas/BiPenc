import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';

import 'impresion_formato.dart';

/// Constructor modular de secciones para comprobantes de venta termicos.
class ImpresionTicketSecciones {
  ImpresionTicketSecciones._();

  static const String _terminosDefault =
      'CAMBIOS Y DEVOLUCIONES: Max. 48h con boleta/ticket y producto sin uso en empaque original. Luces probadas en tienda o liquidacion no tienen cambio.';

  /// Carga la configuracion termica o de negocio persistida en preferencias.
  static Future<ConfiguracionNegocio> leerConfigNegocio(
    SharedPreferences prefs,
  ) async {
    final def = ConfiguracionNegocio.defaultConfig();
    return ConfiguracionNegocio(
      nombre: prefs.getString('thermal_nombre') ??
          prefs.getString('biz_nombre') ??
          def.nombre,
      ruc: prefs.getString('thermal_ruc') ??
          prefs.getString('biz_ruc') ??
          def.ruc,
      direccion: prefs.getString('thermal_dir') ??
          prefs.getString('biz_dir') ??
          def.direccion,
      telefono: prefs.getString('thermal_tel') ??
          prefs.getString('biz_tel') ??
          def.telefono,
      mensajeDespedida: prefs.getString('thermal_msg') ??
          prefs.getString('biz_msg') ??
          def.mensajeDespedida,
      serie: prefs.getString('biz_serie') ?? def.serie,
    );
  }

  /// Emite comandos de reinicio, pagina de codigos, Font A y ancho 80 mm.
  static List<int> construirInicializacion({
    required Generator generator,
    required String safeCodePage,
    required bool is80mm,
  }) {
    final bytes = <int>[
      ...generator.reset(),
      ...generator.setGlobalCodeTable(safeCodePage),
      0x1B, 0x4D, 0x00, 0x1B, 0x21, 0x00, 0x1B, 0x32,
    ];
    if (is80mm) {
      bytes.addAll(const <int>[0x1D, 0x4C, 0x00, 0x00, 0x1D, 0x57, 0x40, 0x02]);
    }
    return bytes;
  }

  /// Construye encabezado del emisor, tipo de comprobante y datos del cliente.
  static Future<List<int>> construirEncabezadoVenta({
    required Generator generator,
    required ConfiguracionNegocio config,
    required List<int>? logoBytes,
    required DateTime fecha,
    required String tipo,
    required String? correlativo,
    required String? cliente,
    required String? dniRuc,
    required String? vendedor,
    required String? metodoPago,
    required int rawWidth,
  }) async {
    final bytes = <int>[];
    if (logoBytes != null && logoBytes.isNotEmpty) {
      bytes.addAll(logoBytes);
      bytes.addAll(generator.feed(1));
    }
    final upperNombre = config.nombre.toUpperCase();
    final nombreNegocio =
        upperNombre.contains('E.I.R.L') ? upperNombre : '$upperNombre E.I.R.L.';
    bytes.addAll(
        ImpresionFormato.rawCentered(nombreNegocio, bold: true, width: rawWidth));
    bytes.addAll(ImpresionFormato.rawCentered('RUC: ${config.ruc}',
        bold: true, width: rawWidth));
    bytes.addAll(ImpresionFormato.rawCentered(config.direccion, width: rawWidth));
    if (config.telefono.isNotEmpty) {
      bytes.addAll(ImpresionFormato.rawCentered('WhatsApp: ${config.telefono}',
          width: rawWidth));
    }
    bytes.addAll(ImpresionFormato.rawLine('=' * rawWidth));

    final modoPrueba = await ServicioConfiguracion.getModoPrueba();
    final titulo = modoPrueba
        ? 'DOCUMENTO NO VÁLIDO / PRUEBA'
        : ImpresionFormato.normalizeForEscPos(tipo.toUpperCase());
    final correlativoFinal = (correlativo != null && correlativo.contains('-'))
        ? correlativo
        : '${config.serie}-${correlativo ?? "00000"}';
    bytes.addAll(ImpresionFormato.rawCentered(
        ImpresionFormato.formatFechaTicket(fecha),
        width: rawWidth));
    bytes.addAll(generator.feed(1));
    bytes.addAll(
        ImpresionFormato.rawCentered(titulo, bold: true, width: rawWidth));
    bytes.addAll(ImpresionFormato.rawCentered(correlativoFinal,
        bold: true, width: rawWidth));
    bytes.addAll(generator.feed(1));
    bytes.addAll(_construirBloqueCliente(
      cliente: cliente,
      dniRuc: dniRuc,
      vendedor: vendedor,
      metodoPago: metodoPago,
      rawWidth: rawWidth,
    ));
    return bytes;
  }

  static List<int> _construirBloqueCliente({
    required String? cliente,
    required String? dniRuc,
    required String? vendedor,
    required String? metodoPago,
    required int rawWidth,
  }) {
    final bytes = <int>[];
    final clienteTexto = ImpresionFormato.normalizeForEscPos(
      'Cliente: ${(cliente ?? "PUBLICO GENERAL").toUpperCase()}',
    );
    for (final line in ImpresionFormato.wrapText(clienteTexto, rawWidth)) {
      bytes.addAll(ImpresionFormato.rawLine(line));
    }
    if (dniRuc != null && dniRuc.isNotEmpty && dniRuc != '00000000') {
      bytes.addAll(ImpresionFormato.rawLine(
          '${ImpresionFormato.labelDocumento(dniRuc)}: $dniRuc'));
    }
    if (vendedor != null && vendedor.isNotEmpty) {
      bytes.addAll(ImpresionFormato.rawLine('Atendido: $vendedor'));
    }
    if (metodoPago != null && metodoPago.isNotEmpty) {
      bytes.addAll(ImpresionFormato.rawLine(
          'Pago: ${ImpresionFormato.labelMetodoPago(metodoPago)}'));
    }
    bytes.addAll(ImpresionFormato.rawLine('-' * rawWidth));
    return bytes;
  }

  /// Construye la tabla de productos (4 columnas en 80 mm o 3 en 58 mm).
  static List<int> construirItemsVenta({
    required List<ItemCarrito> items,
    required bool is80mm,
    required int rawWidth,
  }) {
    final bytes = <int>[];
    if (is80mm && rawWidth >= 47) {
      final header4 =
          '${'CNT'.padRight(4)}${'DESCRIPCION'.padRight(25)}${'P.UNIT'.padLeft(9)}${'IMPORTE'.padLeft(9)}';
      bytes.addAll(ImpresionFormato.rawLine(header4, bold: true));
      bytes.addAll(ImpresionFormato.rawLine('-' * rawWidth));
      for (final item in items) {
        for (final line in ImpresionFormato.buildItemLines4Col(item)) {
          bytes.addAll(ImpresionFormato.rawLine(line));
        }
      }
    } else {
      const qtyCol = 4;
      const amountCol = 12;
      final productCol = (rawWidth - qtyCol - amountCol - 2).clamp(10, 40);
      final header =
          '${'CANT'.padRight(qtyCol)} ${'PRODUCTO'.padRight(productCol)} ${'IMPORTE'.padLeft(amountCol)}';
      bytes.addAll(ImpresionFormato.rawLine(header, bold: true));
      bytes.addAll(ImpresionFormato.rawLine('-' * rawWidth));
      for (final item in items) {
        final lines = ImpresionFormato.buildItemLines(
          item: item,
          qtyCol: qtyCol,
          productCol: productCol,
          amountCol: amountCol,
          lineWidth: rawWidth,
        );
        for (final line in lines) {
          bytes.addAll(ImpresionFormato.rawLine(line));
        }
      }
    }
    bytes.addAll(ImpresionFormato.rawLine('-' * rawWidth));
    return bytes;
  }

  /// Construye el bloque de totales y devuelve los bytes junto al IGV calculado.
  static Future<(List<int>, double)> construirTotalesVenta({
    required Generator generator,
    required double total,
    required double ahorroMayorista,
    required String? metodoPago,
    required double? montoRecibido,
    required double? vuelto,
    required double? subtotalSinIgv,
    required double? igvValue,
    required double? tasaIgv,
    required int rawWidth,
  }) async {
    final ivaRate = tasaIgv ?? await ServicioConfiguracion.obtenerIGVActual();
    final desglose = CalculadorFiscal.desglosar(total, tasa: ivaRate);
    final subtotalCalc = subtotalSinIgv ?? desglose.operacionGravada;
    final igvCalc = igvValue ?? desglose.igv;
    final igvLabel = (ivaRate * 100).toStringAsFixed(0);
    final bytes = <int>[
      ...ImpresionFormato.rawLine(
          ImpresionFormato.lineTotal('OP. GRAVADA', subtotalCalc, width: rawWidth)),
    ];

    if (ahorroMayorista > 0) {
      bytes.addAll(ImpresionFormato.rawLine(
          ImpresionFormato.lineTotal('Descuento', -ahorroMayorista, width: rawWidth)));
    }
    if (metodoPago != null &&
        metodoPago.toLowerCase() == 'efectivo' &&
        montoRecibido != null &&
        montoRecibido > 0) {
      final vueltoCalc =
          (vuelto ?? (montoRecibido - total)).clamp(0, double.infinity);
      bytes.addAll(ImpresionFormato.rawLine(
          ImpresionFormato.lineTotal('Recibido', montoRecibido, width: rawWidth)));
      bytes.addAll(ImpresionFormato.rawLine(
          ImpresionFormato.lineTotal('Vuelto', vueltoCalc, width: rawWidth),
          bold: true));
    }

    bytes.addAll(ImpresionFormato.rawLine(
        ImpresionFormato.lineTotal('IGV ($igvLabel%)', igvCalc, width: rawWidth)));
    bytes.addAll(generator.feed(1));
    bytes.addAll(ImpresionFormato.rawLine(
        ImpresionFormato.lineTotal('TOTAL A PAGAR', total, width: rawWidth),
        bold: true,
        doubleHeight: true));
    bytes.addAll(ImpresionFormato.rawCentered(
        'SON: ${total.toStringAsFixed(2)} SOLES',
        width: rawWidth));
    bytes.addAll(generator.feed(1));
    return (bytes, igvCalc);
  }

  /// Construye el pie legal deduplicado, terminos en Font B y corte de papel.
  static List<int> construirPieVenta({
    required Generator generator,
    required ConfiguracionNegocio config,
    required String terminosPref,
    required bool esNotaVenta,
    required bool esFactura,
    required bool tieneHashSunat,
    required bool is80mm,
    required int rawWidth,
  }) {
    final bytes = <int>[...ImpresionFormato.rawLine('-' * rawWidth)];
    bytes.addAll(_construirLeyendaLegal(
      esNotaVenta: esNotaVenta,
      esFactura: esFactura,
      tieneHashSunat: tieneHashSunat,
      rawWidth: rawWidth,
    ));

    final msgDespedida = config.mensajeDespedida.trim().isNotEmpty
        ? config.mensajeDespedida.trim()
        : 'Gracias por su preferencia';
    final msgLower = msgDespedida.toLowerCase();
    if (!esNotaVenta &&
        !msgLower.contains('1993') &&
        !msgLower.contains('precios justos')) {
      bytes.addAll(ImpresionFormato.rawCentered(
          'Desde 1993 vendiendo a precios justos',
          width: rawWidth));
    }
    bytes.addAll(
        ImpresionFormato.rawCentered(msgDespedida, bold: true, width: rawWidth));

    final terminos =
        terminosPref.isNotEmpty ? terminosPref : _terminosDefault;
    bytes.addAll(ImpresionFormato.rawLine('-' * rawWidth));
    bytes.addAll(ImpresionFormato.rawCentered(
      terminos,
      fontB: true,
      width: is80mm ? 62 : 41,
    ));
    bytes.addAll(const <int>[0x1B, 0x4D, 0x00]);
    bytes.addAll(generator.feed(5));
    bytes.addAll(generator.cut());
    return bytes;
  }

  static List<int> _construirLeyendaLegal({
    required bool esNotaVenta,
    required bool esFactura,
    required bool tieneHashSunat,
    required int rawWidth,
  }) {
    if (esNotaVenta) {
      return <int>[
        ...ImpresionFormato.rawCentered('NOTA DE VENTA - CONTROL INTERNO',
            bold: true, width: rawWidth),
        ...ImpresionFormato.rawCentered(
            'ESTE DOCUMENTO NO TIENE VALIDEZ TRIBUTARIA',
            width: rawWidth),
      ];
    }
    final tituloLegal = esFactura
        ? 'FACTURA ELECTRONICA'
        : 'BOLETA DE VENTA ELECTRONICA';
    if (tieneHashSunat) {
      return <int>[
        ...ImpresionFormato.rawCentered('REPRESENTACION IMPRESA DE LA',
            width: rawWidth),
        ...ImpresionFormato.rawCentered(tituloLegal,
            bold: true, width: rawWidth),
        ...ImpresionFormato.rawCentered('Consulte en sunat.gob.pe',
            width: rawWidth),
      ];
    }
    return <int>[
      ...ImpresionFormato.rawCentered('$tituloLegal - PENDIENTE SUNAT',
          bold: true, width: rawWidth),
      ...ImpresionFormato.rawCentered(
          'Se validara al sincronizar en sunat.gob.pe',
          width: rawWidth),
    ];
  }
}
