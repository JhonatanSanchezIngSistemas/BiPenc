part of '../servicio_impresion.dart';

mixin _ImpresionTickets on _ConexionImpresion, _ImpresionImagen {
  // ── CONFIGURACIÓN DE NEGOCIO ──────────────────────────────────────────────
  Future<ConfiguracionNegocio> _getConfig() async {
    final prefs = await SharedPreferences.getInstance();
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
      telefono:
          prefs.getString('thermal_tel') ?? prefs.getString('biz_tel') ?? def.telefono,
      mensajeDespedida: prefs.getString('thermal_msg') ??
          prefs.getString('biz_msg') ??
          def.mensajeDespedida,
      serie: prefs.getString('biz_serie') ?? def.serie,
    );
  }

  // ── API PÚBLICA ───────────────────────────────────────────────────────────
  List<int> _buildHeaderComanda(
    Generator generator,
    Pedido pedido,
    ConfiguracionNegocio config,
    int lineWidth,
  ) {
    List<int> bytes = [];
    bytes += _printCentered(generator, _normalize(config.nombre.toUpperCase()),
        bold: true, width: lineWidth);
    bytes += _printCentered(generator, 'COMANDA DE ALISTAMIENTO', bold: true);
    bytes += _printCentered(generator, 'PEDIDO ${pedido.codigoDisplay}', bold: true);
    bytes += generator.hr(ch: '=');
    bytes += generator.text(_normalize('CLIENTE: ${pedido.clienteNombre}'));
    if (pedido.clienteTelefono != null && pedido.clienteTelefono!.isNotEmpty) {
      bytes += generator.text(_normalize('TEL: ${pedido.clienteTelefono}'));
    }
    bytes += generator.text(_normalize('ORIGEN: ${pedido.origen}'));
    final fechaStr = DateFormat('dd/MM/yyyy HH:mm').format(pedido.createdAt);
    bytes += generator.text(_normalize('FECHA REG: $fechaStr'));
    if (pedido.expiraAt != null) {
      final expStr = DateFormat('HH:mm').format(pedido.expiraAt!);
      bytes += generator.text(_normalize('RESERVA HASTA: $expStr'));
    }
    bytes += generator.hr(ch: '-');
    return bytes;
  }

  List<int> _buildItemsComanda(
    Generator generator,
    List<dynamic> items,
  ) {
    List<int> bytes = [];
    bytes += generator.text(_normalize('CANT  PRODUCTO / DETALLE'));
    bytes += generator.hr(ch: '-');
    for (final it in items) {
      final map = it is Map ? it : {};
      final cant = map['cantidad'] ?? 1;
      final nom = map['nombre'] ?? map['name'] ?? 'Producto';
      bytes += generator.text(_normalize('$cant x $nom'));
    }
    bytes += generator.hr(ch: '-');
    return bytes;
  }

  List<int> _buildFooterComanda(
    Generator generator,
    Pedido pedido,
  ) {
    List<int> bytes = [];
    final total = pedido.totalEstimado ?? pedido.totalLista;
    bytes += generator.text(_normalize('TOTAL REF: S/ ${total.toStringAsFixed(2)}'));
    bytes += generator.text(_normalize('ESTADO: ${pedido.estado}'));
    if (pedido.notas != null && pedido.notas!.isNotEmpty) {
      bytes += generator.text(_normalize('NOTAS: ${pedido.notas}'));
    }
    bytes += generator.feed(1);
    bytes += _printCentered(generator, '** SEPARAR MERCADERIA **', bold: true);
    bytes += generator.feed(3);
    bytes += generator.cut();
    return bytes;
  }

  /// Imprime una comanda física de alistamiento y picking para un pedido
  Future<bool> imprimirComandaAlistamiento(Pedido pedido) async {
    final prefs = await SharedPreferences.getInstance();
    final config = await _getConfig();
    final is80mm =
        (prefs.getString('thermal_paper_size') ?? '80').trim() == '80';
    final lineWidth = is80mm ? ServicioImpresion._lineChars80 : ServicioImpresion._lineChars58;
    final profile = await CapabilityProfile.load();
    final generator = Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
    final safeCodePage = _sanitizeCodePage(
      prefs.getString('thermal_code_page') ?? ServicioImpresion._forcedCodePage,
    );

    List<int> bytes = [];
    bytes += generator.reset();
    bytes += generator.setGlobalCodeTable(safeCodePage);
    bytes += _buildHeaderComanda(generator, pedido, config, lineWidth);
    bytes += _buildItemsComanda(generator, pedido.items);
    bytes += _buildFooterComanda(generator, pedido);

    bool conectado = await PrintBluetoothThermal.connectionStatus;
    if (!conectado) {
      await intentarReconectar();
      conectado = await PrintBluetoothThermal.connectionStatus;
    }

    if (!conectado || ServicioImpresion.debugForceError) {
      await ColaImpresion.encolarImpresion(
        bytes: bytes,
        tipoComprobante: 'COMANDA',
        ventaId: pedido.codigoDisplay,
      );
      return false;
    }

    return await PrintBluetoothThermal.writeBytes(bytes)
        .timeout(const Duration(seconds: 8), onTimeout: () => false);
  }

  Future<bool> imprimirTicketCortesia(
    ProveedorCaja estadoPos, {
    double ahorroMayorista = 0.0,
  }) {
    return imprimirVenta(
      items: estadoPos.items,
      total: estadoPos.totalCobrar,
      ahorroMayorista: ahorroMayorista,
    );
  }

  /// Imprime un comprobante formal con QR code
  Future<bool> imprimirComprobante(Venta venta,
      {String turnoEstado = 'Abierto'}) async {
    RegistroApp.info('Iniciando impresión de comprobante: ${venta.id}',
        tag: 'PRINT');
    final vendedor = await ServicioImpresion.obtenerAliasVendedor();
    final correlativo = _formatCorrelativo(venta);
    return imprimirVenta(
      items: venta.items,
      total: venta.total,
      subtotalSinIgv: venta.operacionGravada,
      igvValue: venta.igv,
      tipo: venta.tipoComprobante == TipoComprobante.factura
          ? 'FACTURA ELECTRÓNICA'
          : (venta.tipoComprobante == TipoComprobante.notaVenta
              ? 'NOTA DE VENTA'
              : 'BOLETA ELECTRÓNICA'),
      correlativo: venta.correlativo?.isNotEmpty == true
          ? venta.correlativo
          : correlativo,
      cliente: venta.nombreCliente,
      dniRuc: venta.documentoCliente,
      vendedor: vendedor,
      turnoEstado: turnoEstado,
      ventaId: venta.id,
      metodoPago: venta.metodoPago.name,
      montoRecibido: venta.montoRecibido,
      vuelto: venta.vuelto,
      fechaVenta: venta.fecha,
      incluirQr: !ServicioImpresion._disableQrOnThermal,
      hashCpb: venta.hashCpb,
    );
  }

  String _formatCorrelativo(Venta venta) {
    final raw = (venta.correlativo?.trim().isNotEmpty == true)
        ? venta.correlativo!.trim()
        : venta.id.trim();
    if (raw.contains('-')) return raw;
    return raw.length >= 8
        ? raw.substring(raw.length - 8)
        : raw.padLeft(8, '0');
  }

  /// Genera el contenido del QR code para SUNAT (10 campos oficiales)
  String _generarQRContent({
    required String ruc,
    required String tipoDoc,
    required String serie,
    required String correlativo,
    required double total,
    required double igv,
    required DateTime fechaEmision,
    String? dniRuc,
    String? hashCpb,
  }) {
    final docClean = (dniRuc ?? '').trim();
    final esVarios = docClean.isEmpty || docClean == '00000000' || docClean == '-';
    final tipoDocCli = esVarios ? '-' : (docClean.length == 11 ? '6' : '1');
    final numDocCli = esVarios ? '-' : docClean;
    return GeneradorQrSunat.construirCadena(
      rucEmisor: ruc,
      tipoComprobante: tipoDoc,
      serie: serie,
      correlativo: correlativo,
      totalIgv: igv,
      totalVenta: total,
      fechaEmision: fechaEmision,
      tipoDocCliente: tipoDocCli,
      numDocCliente: numDocCli,
      hashDigest: hashCpb,
    );
  }

  /// Renderiza una cadena QR como imagen raster monocroma con ancho múltiplo
  /// exacto de 8 px (requerido por ESC/POS GS v 0) para evitar corrupción de bytes.
  img.Image _renderQrRaster(String data, {required int targetPx}) {
    final qrCode = QrCode.fromData(
      data: data,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    );
    final qrImage = QrImage(qrCode);
    final modules = qrImage.moduleCount;
    const quiet = 2;
    final totalModules = modules + (quiet * 2);
    final scale = (targetPx ~/ totalModules).clamp(2, 8);
    final qrDim = totalModules * scale;
    // Redondear al siguiente múltiplo de 8 para compatibilidad estricta ESC/POS
    final canvasDim = ((qrDim + 7) ~/ 8) * 8;
    final offset = (canvasDim - qrDim) ~/ 2;

    final image = img.Image(width: canvasDim, height: canvasDim, numChannels: 3);
    img.fill(image, color: img.ColorRgb8(255, 255, 255));
    final black = img.ColorRgb8(0, 0, 0);

    for (var y = 0; y < modules; y++) {
      for (var x = 0; x < modules; x++) {
        if (qrImage.isDark(y, x)) {
          final px = offset + (x + quiet) * scale;
          final py = offset + (y + quiet) * scale;
          img.fillRect(
            image,
            x1: px,
            y1: py,
            x2: px + scale - 1,
            y2: py + scale - 1,
            color: black,
          );
        }
      }
    }
    return image;
  }

  /// Envía bytes a la impresora Bluetooth en bloques pequeños para no desbordar
  /// el buffer SPP al imprimir imágenes/QR raster.
  Future<bool> _writeBytesChunked(List<int> bytes) async {
    const chunkSize = 512;
    for (var i = 0; i < bytes.length; i += chunkSize) {
      final end = (i + chunkSize < bytes.length) ? i + chunkSize : bytes.length;
      final ok = await PrintBluetoothThermal.writeBytes(bytes.sublist(i, end))
          .timeout(const Duration(seconds: 6), onTimeout: () => false);
      if (!ok) return false;
      if (end < bytes.length) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    }
    return true;
  }

  /// Método genérico para imprimir una venta con QR code mejorado
  Future<bool> imprimirVenta({
    required List<ItemCarrito> items,
    required double total,
    double ahorroMayorista = 0.0,
    String? correlativo,
    String? cliente,
    String? dniRuc,
    String tipo = 'TICKET',
    String? vendedor,
    String turnoEstado = 'Abierto',
    String? ventaId,
    String? metodoPago,
    double? montoRecibido,
    double? vuelto,
    double? subtotalSinIgv,
    double? igvValue,
    double? tasaIgv,
    DateTime? fechaVenta,
    bool incluirQr = true,
    String? hashCpb,
  }) async {
    RegistroApp.debug('Verificando conexión BT para imprimir', tag: 'PRINT');
    bool conectado = await PrintBluetoothThermal.connectionStatus;
    if (!conectado) {
      RegistroApp.info('Bluetooth no conectado, intentando reconectar...',
          tag: 'PRINT');
      await intentarReconectar();
      conectado = await PrintBluetoothThermal.connectionStatus;
    }

    if (!conectado) {
      RegistroApp.error('Fallo de conexión BT. Abortando impresión.',
          tag: 'PRINT');
    }

    final config = await _getConfig();
    final prefs = await SharedPreferences.getInstance();
    final paperSize = (prefs.getString('thermal_paper_size') ?? '80').trim();
    final is80mm = paperSize == '80';
    final lineWidth =
        is80mm ? ServicioImpresion._lineChars80 : ServicioImpresion._lineChars58;
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
    List<int> bytes = [];
    final safeCodePage = _sanitizeCodePage(
      prefs.getString('thermal_code_page') ?? ServicioImpresion._forcedCodePage,
    );

    // ── INICIALIZACIÓN ───────────────────────────────────────────────────
    bytes += generator.reset();
    bytes += generator.setGlobalCodeTable(safeCodePage);
    // Fuerza Font A (12x24), modo normal e interlineado estándar en POS E802B
    bytes += <int>[0x1B, 0x4D, 0x00, 0x1B, 0x21, 0x00, 0x1B, 0x32];
    if (is80mm) {
      // Fuerza área de impresión completa de 80 mm (576 dots, margen izquierdo 0)
      bytes += <int>[0x1D, 0x4C, 0x00, 0x00, 0x1D, 0x57, 0x40, 0x02];
    }
    RegistroApp.info(
      'Ticket config: paperSize=$paperSize is80mm=$is80mm lineWidth=$lineWidth',
      tag: 'PRINT',
    );

    // ── LOGO Y ENCABEZADO (boleta.md) ────────────────────────────────────
    final logoBytes = await generarBytesLogo(generator, is80mm: is80mm);
    if (logoBytes != null && logoBytes.isNotEmpty) {
      bytes += logoBytes;
      bytes += generator.feed(1);
    }
    bytes += _printCentered(generator, _normalize(config.nombre.toUpperCase()),
        bold: true, width: lineWidth);
    if (!config.nombre.toUpperCase().contains('E.I.R.L')) {
      bytes += _printCentered(
          generator, _normalize('${config.nombre.toUpperCase()} E.I.R.L.'),
          width: lineWidth);
    }
    bytes += _printCentered(generator, 'RUC: ${config.ruc}',
        bold: true, width: lineWidth);
    bytes += _printCentered(generator, config.direccion, width: lineWidth);
    if (config.telefono.isNotEmpty) {
      bytes += _printCentered(generator, 'WhatsApp: ${config.telefono}',
          width: lineWidth);
    }
    bytes += generator.hr(ch: '=');

    // ── INFO TICKET ────────────────────────────────────────────────────────
    final fecha = fechaVenta ?? DateTime.now();
    final fechaStr = ServicioImpresion.formatFechaTicket(fecha);

    bytes += _printCentered(generator, fechaStr, width: lineWidth);
    bytes += generator.feed(1);
    final modoPrueba = await ServicioConfiguracion.getModoPrueba();
    final titulo = modoPrueba
        ? 'DOCUMENTO NO VÁLIDO / PRUEBA'
        : _normalize(tipo.toUpperCase());
    bytes += _printCentered(generator, titulo, bold: true, width: lineWidth);

    final correlativoFinal = (correlativo != null && correlativo.contains('-'))
        ? correlativo
        : '${config.serie}-${correlativo ?? "00000"}';
    bytes += _printCentered(generator, correlativoFinal,
        bold: true, width: lineWidth);
    bytes += generator.feed(1);

    // ── CLIENTE Y METODO PAGO ─────────────────────────────────────────────
    bytes += generator.text(
        _normalize('Cliente: ${(cliente ?? "PUBLICO GENERAL").toUpperCase()}'));
    if (dniRuc != null && dniRuc.isNotEmpty && dniRuc != '00000000') {
      bytes +=
          generator.text(_normalize('${_labelDocumento(dniRuc)}: $dniRuc'));
    }
    if (vendedor != null && vendedor.isNotEmpty) {
      bytes += generator.text(_normalize('Atendido: $vendedor'));
    }
    if (metodoPago != null && metodoPago.isNotEmpty) {
      bytes +=
          generator.text(_normalize('Pago: ${_labelMetodoPago(metodoPago)}'));
    }
    bytes += generator.hr(ch: '-');

    // ── PRODUCTOS ─────────────────────────────────────────────────────────
    if (is80mm && lineWidth >= 48) {
      final header4 =
          '${'CNT'.padRight(4)}${'DESCRIPCION'.padRight(26)}${'P.UNIT'.padLeft(9)}${'IMPORTE'.padLeft(9)}';
      bytes += generator.text(
        _normalize(header4),
        styles: const PosStyles(bold: true),
      );
      bytes += generator.hr(ch: '-');
      for (final item in items) {
        final lines = _buildItemLines4Col(item);
        for (final line in lines) {
          bytes += generator.text(_normalize(line));
        }
      }
    } else {
      const qtyCol = 4;
      const amountCol = 12;
      final productCol = (lineWidth - qtyCol - amountCol - 2).clamp(10, 40);
      final headerLine =
          '${'CANT'.padRight(qtyCol)} ${'PRODUCTO'.padRight(productCol)} ${'IMPORTE'.padLeft(amountCol)}';
      bytes += generator.text(
        _normalize(headerLine),
        styles: const PosStyles(bold: true),
      );
      bytes += generator.hr(ch: '-');
      for (final item in items) {
        final lines = _buildItemLines(
          item: item,
          qtyCol: qtyCol,
          productCol: productCol,
          amountCol: amountCol,
          lineWidth: lineWidth,
        );
        for (final line in lines) {
          bytes += generator.text(_normalize(line));
        }
      }
    }
    bytes += generator.hr(ch: '-');

    // ── TOTALES ───────────────────────────────────────────────────────────
    final ivaRate = tasaIgv ?? await ServicioConfiguracion.obtenerIGVActual();
    final desglose = CalculadorFiscal.desglosar(total, tasa: ivaRate);
    final subtotalCalc = subtotalSinIgv ?? desglose.operacionGravada;
    final igvCalc = igvValue ?? desglose.igv;
    final igvPercentLabel = (ivaRate * 100).toStringAsFixed(0);

    bytes += generator.text(
        _normalize(_lineTotal('OP. GRAVADA', subtotalCalc, width: lineWidth)));

    if (ahorroMayorista > 0) {
      bytes += generator.text(_normalize(
          _lineTotal('Descuento', -ahorroMayorista, width: lineWidth)));
    }

    if (metodoPago != null &&
        metodoPago.toLowerCase() == 'efectivo' &&
        montoRecibido != null &&
        montoRecibido > 0) {
      bytes += generator.text(
          _normalize(_lineTotal('Recibido', montoRecibido, width: lineWidth)));
      final vueltoCalc =
          (vuelto ?? (montoRecibido - total)).clamp(0, double.infinity);
      bytes += generator.text(
        _normalize(_lineTotal('Vuelto', vueltoCalc, width: lineWidth)),
        styles: const PosStyles(bold: true),
      );
    }

    bytes += generator.text(_normalize(
        _lineTotal('IGV ($igvPercentLabel%)', igvCalc, width: lineWidth)));
    bytes += generator.feed(1);
    bytes += generator.text(
      _normalize(_lineTotal('TOTAL A PAGAR', total, width: lineWidth)),
      styles: const PosStyles(bold: true, height: PosTextSize.size2),
    );
    bytes += _printCentered(
      generator,
      _normalize('SON: ${total.toStringAsFixed(2)} SOLES'),
      width: lineWidth,
    );

    bytes += generator.feed(1);

    // ── QR CODE: Nota de Venta -> QR interno | Boleta/Factura -> QR SUNAT ──
    final esNotaVenta =
        tipo.toUpperCase().contains('NOTA') || tipo.toUpperCase().contains('TICKET');
    final esFactura = tipo.toUpperCase().contains('FACTURA');
    final tieneHashSunat = (hashCpb ?? '').trim().isNotEmpty;

    if (incluirQr && correlativo != null && correlativo.isNotEmpty) {
      try {
        final String qrContent;
        final String qrTitulo;
        if (esNotaVenta) {
          final fechaIso = DateFormat('yyyy-MM-dd').format(fecha);
          qrContent = 'BIPENC|NV|$correlativo|${total.toStringAsFixed(2)}|$fechaIso';
          qrTitulo = 'QR Interno (Control de Tienda)';
        } else if (correlativo.contains('-')) {
          qrContent = _generarQRContent(
            ruc: config.ruc,
            tipoDoc: esFactura ? '01' : '03',
            serie: correlativo.split('-').first,
            correlativo: correlativo.split('-').last,
            total: total,
            igv: igvCalc,
            fechaEmision: fecha,
            dniRuc: dniRuc,
            hashCpb: hashCpb,
          );
          qrTitulo = tieneHashSunat
              ? 'Escanea el QR (Valida en SUNAT)'
              : 'QR Referencial (Pendiente SUNAT)';
        } else {
          qrContent = '';
          qrTitulo = '';
        }

        if (qrContent.isNotEmpty) {
          bytes += generator.feed(1);
          bytes += _printCentered(generator, qrTitulo, width: lineWidth);
          final qrBitmap = _renderQrRaster(
            qrContent,
            targetPx: is80mm ? 280 : 210,
          );
          bytes += generator.imageRaster(qrBitmap, align: PosAlign.center);
          bytes += generator.feed(1);
        }
      } catch (e) {
        RegistroApp.warn('Error generando QR: $e', tag: 'PRINT');
      }
    }

    // ── PIE DE TICKET ─────────────────────────────────────────────────────
    bytes += generator.hr(ch: '-');
    if (esNotaVenta) {
      bytes += _printCentered(generator, 'NOTA DE VENTA - CONTROL INTERNO', bold: true, width: lineWidth);
      bytes += _printCentered(generator, 'ESTE DOCUMENTO NO TIENE VALIDEZ TRIBUTARIA', width: lineWidth);
    } else {
      final tituloLegal = esFactura
          ? 'FACTURA ELECTRONICA'
          : 'BOLETA DE VENTA ELECTRONICA';
      if (tieneHashSunat) {
        bytes += _printCentered(generator, 'REPRESENTACION IMPRESA DE LA', width: lineWidth);
        bytes += _printCentered(generator, tituloLegal, bold: true, width: lineWidth);
        bytes += _printCentered(generator, 'Hash: ${hashCpb!.trim()}', width: lineWidth);
        bytes += _printCentered(generator, 'Consulte en sunat.gob.pe', width: lineWidth);
      } else {
        bytes += _printCentered(generator, '$tituloLegal - PENDIENTE SUNAT', bold: true, width: lineWidth);
        bytes += _printCentered(generator, 'Se validara al sincronizar en sunat.gob.pe', width: lineWidth);
      }
      bytes += _printCentered(generator, 'Desde 1993 vendiendo a precios justos', width: lineWidth);
    }

    final msgDespedida = config.mensajeDespedida.isNotEmpty
        ? config.mensajeDespedida
        : 'Gracias por su compra!';
    bytes +=
        _printCentered(generator, msgDespedida, bold: true, width: lineWidth);

    final terminosPref = (prefs.getString('thermal_terminos') ?? '').trim();
    final terminos = terminosPref.isNotEmpty
        ? terminosPref
        : 'CAMBIOS Y DEVOLUCIONES: Max. 48h con boleta/ticket y producto sin uso en empaque original. Luces probadas en tienda o liquidacion no tienen cambio.';
    bytes += generator.hr(ch: '-');
    for (final line in ServicioImpresion._wrapText(
        _normalize(terminos), is80mm ? 64 : 42)) {
      bytes += generator.text(
        line,
        styles: const PosStyles(
          align: PosAlign.center,
          fontType: PosFontType.fontB,
        ),
      );
    }

    // Restaurar Font A antes del corte para no dejar Font B activo
    bytes += <int>[0x1B, 0x4D, 0x00];

    // ── CORTE ─────────────────────────────────────────────────────────────
    bytes += generator.feed(3);
    bytes += generator.cut();

    // ── ENVÍO A IMPRESORA ────────────────────────────────────────────────
    final docId = ventaId ?? correlativo ?? '';
    if (!conectado || ServicioImpresion.debugForceError) {
      await ColaImpresionRemota.publicarTrabajo(
        bytes: bytes,
        tipoComprobante: tipo,
        ventaId: docId,
      );
      await ColaImpresion.encolarImpresion(
        bytes: bytes,
        tipoComprobante: tipo,
        ventaId: docId,
      );
      return false;
    }

    var result = await _writeBytesChunked(bytes);
    RegistroApp.info('writeBytes ticket result=$result incluirQr=$incluirQr',
        tag: 'PRINT');
    if (!result) {
      await intentarReconectar();
      final reconnectOk = await PrintBluetoothThermal.connectionStatus;
      if (reconnectOk) {
        result = await _writeBytesChunked(bytes);
        RegistroApp.info('writeBytes ticket retry result=$result', tag: 'PRINT');
      }
    }
    if (result) {
      // Libera el Bluetooth tras 2.2s para asegurar que termine de imprimir el QR
      Future<void>.delayed(const Duration(milliseconds: 2200), () async {
        try {
          await PrintBluetoothThermal.disconnect;
        } catch (e, st) {
          RegistroApp.warn(
            'Error liberando Bluetooth tras imprimir ticket',
            tag: 'PRINT',
            error: e,
            stackTrace: st,
          );
        }
      });
    } else {
      await ColaImpresionRemota.publicarTrabajo(
        bytes: bytes,
        tipoComprobante: tipo,
        ventaId: docId,
      );
      await ColaImpresion.encolarImpresion(
        bytes: bytes,
        tipoComprobante: tipo,
        ventaId: docId,
      );
    }
    return result;
  }

  /// Imprime ticket de cierre de caja
  Future<bool> imprimirTicketCierre(String ticketText) async {
    bool conectado = await PrintBluetoothThermal.connectionStatus;
    if (!conectado) {
      await intentarReconectar();
      conectado = await PrintBluetoothThermal.connectionStatus;
    }

    final prefs = await SharedPreferences.getInstance();
    final paperSize = (prefs.getString('thermal_paper_size') ?? '80').trim();
    final is80mm = paperSize == '80';
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
    List<int> bytes = [];

    bytes += generator.reset();
    bytes += generator.setGlobalCodeTable(
      _sanitizeCodePage(
          prefs.getString('thermal_code_page') ??
              ServicioImpresion._forcedCodePage),
    );
    bytes += generator.text(ticketText,
        styles: const PosStyles(align: PosAlign.left));
    bytes += generator.feed(3);
    bytes += generator.cut();

    if (!conectado || ServicioImpresion.debugForceError) {
      await ColaImpresion.encolarImpresion(
          bytes: bytes, tipoComprobante: 'CIERRE', ventaId: '');
      return false;
    }

    final result = await PrintBluetoothThermal.writeBytes(bytes)
        .timeout(const Duration(seconds: 8), onTimeout: () => false);
    if (!result) {
      await ColaImpresion.encolarImpresion(
          bytes: bytes, tipoComprobante: 'CIERRE', ventaId: '');
    }
    return result;
  }

  /// Imprime un ticket corto para calibrar ancho, centrado y caracteres.
  Future<bool> imprimirPruebaCalibracion() async {
    bool conectado = await PrintBluetoothThermal.connectionStatus;
    if (!conectado) {
      await intentarReconectar();
      conectado = await PrintBluetoothThermal.connectionStatus;
    }

    final config = await _getConfig();
    final prefs = await SharedPreferences.getInstance();
    final paperSize = (prefs.getString('thermal_paper_size') ?? '80').trim();
    final is80mm = paperSize == '80';
    final lineWidth =
        is80mm ? ServicioImpresion._lineChars80 : ServicioImpresion._lineChars58;
    final codePage = _sanitizeCodePage(
      prefs.getString('thermal_code_page') ?? ServicioImpresion._forcedCodePage,
    );

    final profile = await CapabilityProfile.load();
    final generator =
        Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
    List<int> bytes = [];

    bytes += generator.reset();
    bytes += generator.setGlobalCodeTable(codePage);
    bytes += _printCentered(
      generator,
      _normalize(config.nombre.toUpperCase()),
      bold: true,
      width: lineWidth,
    );
    bytes += _printCentered(
      generator,
      'PRUEBA DE IMPRESION',
      bold: true,
      width: lineWidth,
    );
    bytes += _printCentered(
      generator,
      '${is80mm ? "80" : "58"}mm  |  $codePage',
      width: lineWidth,
    );
    bytes += generator.hr(ch: '-');
    bytes += generator.text(
        _normalize(ServicioImpresion._lineJoin('|IZQUIERDA', 'DERECHA|', lineWidth)));
    bytes += _printCentered(generator, 'CENTRADO OK', width: lineWidth);
    bytes +=
        generator.text(_normalize('1234567890123456789012345678901234567890'));
    bytes += generator
        .text(_normalize(ServicioImpresion.formatFechaTicket(DateTime.now())));
    bytes += generator.hr(ch: '-');
    bytes += _printCentered(generator, 'FIN DE PRUEBA', width: lineWidth);
    bytes += generator.feed(3);
    bytes += generator.cut();

    if (!conectado || ServicioImpresion.debugForceError) {
      await ColaImpresion.encolarImpresion(
        bytes: bytes,
        tipoComprobante: 'TEST',
        ventaId: '',
      );
      return false;
    }

    var result = await PrintBluetoothThermal.writeBytes(bytes)
        .timeout(const Duration(seconds: 8), onTimeout: () => false);
    if (!result) {
      await intentarReconectar();
      final reconnectOk = await PrintBluetoothThermal.connectionStatus;
      if (reconnectOk) {
        result = await PrintBluetoothThermal.writeBytes(bytes);
      }
    }
    if (!result) {
      await ColaImpresion.encolarImpresion(
        bytes: bytes,
        tipoComprobante: 'TEST',
        ventaId: '',
      );
    }
    return result;
  }

  String _normalize(String input) => ServicioImpresion.normalizeForEscPos(input);

  List<int> _printCentered(
    Generator generator,
    String text, {
    bool bold = false,
    int width = ServicioImpresion._lineChars58,
  }) {
    final out = <int>[];
    final normalized = _normalize(text);
    final lines = ServicioImpresion._wrapText(normalized, width);
    for (final line in lines) {
      out.addAll(generator.text(
        line,
        styles: PosStyles(
          bold: bold,
          align: PosAlign.center,
        ),
      ));
    }
    return out;
  }

  String _lineTotal(String label, num amount, {int width = 32}) {
    final left = '$label:';
    final right = 'S/. ${amount.toStringAsFixed(2)}';
    final spaces = width - left.length - right.length;
    if (spaces <= 1) return '$left $right';
    return '$left${' ' * spaces}$right';
  }

  List<String> _buildItemLines4Col(ItemCarrito item) {
    final name = _normalize(item.producto.nombre.trim().toUpperCase());
    final wrapped = ServicioImpresion._wrapText(
      name.isEmpty ? 'PRODUCTO' : name,
      25,
    );
    final qty = '${item.cantidad}'.padRight(4);
    final pUnit = item.precioActual.toStringAsFixed(2).padLeft(9);
    final imp = item.subtotal.toStringAsFixed(2).padLeft(9);
    final firstDesc = (wrapped.isEmpty ? 'PRODUCTO' : wrapped.first).padRight(26);
    final out = <String>['$qty$firstDesc$pUnit$imp'];
    for (int i = 1; i < wrapped.length; i++) {
      out.add('${''.padRight(4)}${wrapped[i].padRight(26)}');
    }
    return out;
  }

  List<String> _buildItemLines({
    required ItemCarrito item,
    required int qtyCol,
    required int productCol,
    required int amountCol,
    required int lineWidth,
  }) {
    return ServicioImpresion._buildItemLinesCore(
      nombre: item.producto.nombre,
      cantidad: item.cantidad,
      precioUnitario: item.precioActual,
      subtotal: item.subtotal,
      qtyCol: qtyCol,
      productCol: productCol,
      amountCol: amountCol,
      lineWidth: lineWidth,
    );
  }

  String _labelDocumento(String value) {
    return ServicioImpresion._labelDocumentoStatic(value);
  }

  String _labelMetodoPago(String metodo) {
    return ServicioImpresion._labelMetodoPagoStatic(metodo);
  }

  String _sanitizeCodePage(String cp) {
    final upper = cp.trim().toUpperCase();
    if (upper == 'CP1252' || upper == 'CP850' || upper == 'CP437') {
      return upper;
    }
    return 'CP1252';
  }
}
