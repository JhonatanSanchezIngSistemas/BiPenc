import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/cola_impresion.dart';
import 'package:bipenc/utilidades/registro_app.dart';

import 'cola_impresion_remota.dart';
import 'impresion_conexion.dart';
import 'impresion_formato.dart';
import 'impresion_imagen.dart';
import 'impresion_qr.dart';
import 'impresion_ticket_secciones.dart';

/// Orquesta la construccion, envio chunked y respaldo en cola de tickets de venta.
class ImpresionTickets {
  /// Crea el orquestador con dependencias de conexion e impresion de imagen.
  ImpresionTickets({
    required ImpresionConexion conexion,
    required ImpresionImagen imagen,
  })  : _conexion = conexion,
        _imagen = imagen;

  final ImpresionConexion _conexion;
  final ImpresionImagen _imagen;

  /// Imprime un ticket de cortesia a partir del carrito actual en caja.
  Future<bool> imprimirTicketCortesia(
    ProveedorCaja estadoPos, {
    double ahorroMayorista = 0.0,
    bool forceError = false,
  }) {
    return imprimirVenta(
      items: estadoPos.items,
      total: estadoPos.totalCobrar,
      ahorroMayorista: ahorroMayorista,
      forceError: forceError,
    );
  }

  /// Imprime un comprobante formal (boleta, factura o nota de venta) con QR.
  /// Si [vendedorOverride] viene poblado, respeta el vendedor original de la venta.
  Future<bool> imprimirComprobante(
    Venta venta, {
    String turnoEstado = 'Abierto',
    String? vendedorOverride,
    required Future<String> Function() obtenerAliasVendedor,
    bool forceError = false,
  }) async {
    RegistroApp.info('Iniciando impresión de comprobante: ${venta.id}',
        tag: 'PRINT');
    final overrideClean = vendedorOverride?.trim() ?? '';
    final vendedor = overrideClean.isNotEmpty
        ? overrideClean
        : await obtenerAliasVendedor();
    final correlativo = ImpresionFormato.formatCorrelativo(venta);
    final tipo = venta.tipoComprobante == TipoComprobante.factura
        ? 'FACTURA ELECTRÓNICA'
        : (venta.tipoComprobante == TipoComprobante.notaVenta
            ? 'NOTA DE VENTA'
            : 'BOLETA ELECTRÓNICA');
    return imprimirVenta(
      items: venta.items,
      total: venta.total,
      subtotalSinIgv: venta.operacionGravada,
      igvValue: venta.igv,
      tipo: tipo,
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
      incluirQr: !ImpresionFormato.disableQrOnThermal,
      hashCpb: venta.hashCpb,
      forceError: forceError,
    );
  }

  /// Construye y transmite un ticket de venta con logo, QR nativo y cola fallback.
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
    bool forceError = false,
  }) async {
    final conectado = await _verificarConexionVenta();
    final prefs = await SharedPreferences.getInstance();
    final config = await ImpresionTicketSecciones.leerConfigNegocio(prefs);
    final paperSize = (prefs.getString('thermal_paper_size') ?? '80').trim();
    final is80mm = paperSize == '80';
    final lineWidth =
        is80mm ? ImpresionFormato.lineChars80 : ImpresionFormato.lineChars58;
    final safeCodePage = ImpresionFormato.sanitizeCodePage(
      prefs.getString('thermal_code_page') ?? ImpresionFormato.forcedCodePage,
    );
    RegistroApp.info(
      'Ticket config: paperSize=$paperSize is80mm=$is80mm lineWidth=$lineWidth',
      tag: 'PRINT',
    );

    final frames = await _ensamblarFramesTicketVenta(
      prefs: prefs,
      config: config,
      is80mm: is80mm,
      safeCodePage: safeCodePage,
      items: items,
      total: total,
      ahorroMayorista: ahorroMayorista,
      correlativo: correlativo,
      cliente: cliente,
      dniRuc: dniRuc,
      tipo: tipo,
      vendedor: vendedor,
      metodoPago: metodoPago,
      montoRecibido: montoRecibido,
      vuelto: vuelto,
      subtotalSinIgv: subtotalSinIgv,
      igvValue: igvValue,
      tasaIgv: tasaIgv,
      fecha: fechaVenta ?? DateTime.now(),
      incluirQr: incluirQr,
      hashCpb: hashCpb,
    );

    return _enviarTicketVenta(
      frames: frames,
      conectado: conectado,
      forceError: forceError,
      incluirQr: incluirQr,
      tipo: tipo,
      docId: ventaId ?? correlativo ?? '',
    );
  }

  Future<bool> _verificarConexionVenta() async {
    RegistroApp.debug('Verificando conexión BT para imprimir', tag: 'PRINT');
    var conectado = await PrintBluetoothThermal.connectionStatus;
    if (!conectado) {
      RegistroApp.info('Bluetooth no conectado, intentando reconectar...',
          tag: 'PRINT');
      await _conexion.intentarReconectar();
      conectado = await PrintBluetoothThermal.connectionStatus;
    }
    if (!conectado) {
      RegistroApp.error('Fallo de conexión BT. Abortando impresión.',
          tag: 'PRINT');
    }
    return conectado;
  }

  Future<List<List<int>>> _ensamblarFramesTicketVenta({
    required SharedPreferences prefs,
    required ConfiguracionNegocio config,
    required bool is80mm,
    required String safeCodePage,
    required List<ItemCarrito> items,
    required double total,
    required double ahorroMayorista,
    required String? correlativo,
    required String? cliente,
    required String? dniRuc,
    required String tipo,
    required String? vendedor,
    required String? metodoPago,
    required double? montoRecibido,
    required double? vuelto,
    required double? subtotalSinIgv,
    required double? igvValue,
    required double? tasaIgv,
    required DateTime fecha,
    required bool incluirQr,
    required String? hashCpb,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
    final rawWidth = is80mm ? 46 : 31;
    final logoFrames = await _imagen.generarFranjasLogo(is80mm: is80mm);
    final esNotaVenta = tipo.toUpperCase().contains('NOTA') ||
        tipo.toUpperCase().contains('TICKET');
    final esFactura = tipo.toUpperCase().contains('FACTURA');
    final tieneHashSunat = (hashCpb ?? '').trim().isNotEmpty;

    final (totalesBytes, igvCalc) =
        await ImpresionTicketSecciones.construirTotalesVenta(
      generator: generator,
      total: total,
      ahorroMayorista: ahorroMayorista,
      metodoPago: metodoPago,
      montoRecibido: montoRecibido,
      vuelto: vuelto,
      subtotalSinIgv: subtotalSinIgv,
      igvValue: igvValue,
      tasaIgv: tasaIgv,
      rawWidth: rawWidth,
    );

    final qrBytes = ImpresionQr.construirBloqueQrVenta(
      generator: generator,
      incluirQr: incluirQr,
      esNotaVenta: esNotaVenta,
      esFactura: esFactura,
      tieneHashSunat: tieneHashSunat,
      is80mm: is80mm,
      rawWidth: rawWidth,
      ruc: config.ruc,
      correlativo: correlativo,
      total: total,
      igvCalc: igvCalc,
      fecha: fecha,
      dniRuc: dniRuc,
      hashCpb: hashCpb,
    );

    final frames = <List<int>>[
      ImpresionTicketSecciones.construirInicializacion(
        generator: generator,
        safeCodePage: safeCodePage,
        is80mm: is80mm,
      ),
      if (logoFrames != null) ...logoFrames,
      await ImpresionTicketSecciones.construirEncabezadoVenta(
        generator: generator,
        config: config,
        logoBytes: null,
        fecha: fecha,
        tipo: tipo,
        correlativo: correlativo,
        cliente: cliente,
        dniRuc: dniRuc,
        vendedor: vendedor,
        metodoPago: metodoPago,
        rawWidth: rawWidth,
      ),
      ImpresionTicketSecciones.construirItemsVenta(
        items: items,
        is80mm: is80mm,
        rawWidth: rawWidth,
      ),
      totalesBytes,
      if (qrBytes.isNotEmpty) qrBytes,
      ImpresionTicketSecciones.construirPieVenta(
        generator: generator,
        config: config,
        terminosPref: (prefs.getString('thermal_terminos') ?? '').trim(),
        esNotaVenta: esNotaVenta,
        esFactura: esFactura,
        tieneHashSunat: tieneHashSunat,
        is80mm: is80mm,
        rawWidth: rawWidth,
      ),
    ];
    return frames;
  }

  Future<bool> _enviarTicketVenta({
    required List<List<int>> frames,
    required bool conectado,
    required bool forceError,
    required bool incluirQr,
    required String tipo,
    required String docId,
  }) async {
    final flatBytes = <int>[for (final f in frames) ...f];
    if (!conectado || forceError) {
      await _encolarTicket(bytes: flatBytes, tipo: tipo, docId: docId);
      return false;
    }

    var result = await _conexion.writeFramesPaced(frames);
    RegistroApp.info(
      'writeFrames ticket result=$result frames=${frames.length} bytes=${flatBytes.length} incluirQr=$incluirQr',
      tag: 'PRINT',
    );
    if (!result) {
      await _conexion.intentarReconectar();
      if (await PrintBluetoothThermal.connectionStatus) {
        result = await _conexion.writeFramesPaced(frames);
        RegistroApp.info('writeFrames ticket retry result=$result', tag: 'PRINT');
      }
    }

    if (result) {
      _programarDesconexionBluetooth();
    } else {
      await _encolarTicket(bytes: flatBytes, tipo: tipo, docId: docId);
    }
    return result;
  }

  void _programarDesconexionBluetooth() {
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
  }

  Future<void> _encolarTicket({
    required List<int> bytes,
    required String tipo,
    required String docId,
  }) async {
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
}
