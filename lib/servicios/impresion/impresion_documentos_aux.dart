import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:intl/intl.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/servicios/cola_impresion.dart';

import 'impresion_conexion.dart';
import 'impresion_formato.dart';
import 'impresion_ticket_secciones.dart';

/// Impresor de documentos termicos auxiliares: comandas, cierre y calibracion.
class ImpresionDocumentosAux {
  ImpresionDocumentosAux(this._conexion);

  final ImpresionConexion _conexion;

  /// Imprime una comanda fisica de alistamiento y picking para un [pedido].
  Future<bool> imprimirComandaAlistamiento(
    Pedido pedido, {
    bool forceError = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final config = await ImpresionTicketSecciones.leerConfigNegocio(prefs);
    final is80mm =
        (prefs.getString('thermal_paper_size') ?? '80').trim() == '80';
    final lineWidth =
        is80mm ? ImpresionFormato.lineChars80 : ImpresionFormato.lineChars58;
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
    final safeCodePage = ImpresionFormato.sanitizeCodePage(
      prefs.getString('thermal_code_page') ?? ImpresionFormato.forcedCodePage,
    );

    final bytes = <int>[
      ...generator.reset(),
      ...generator.setGlobalCodeTable(safeCodePage),
      ..._buildHeaderComanda(generator, pedido, config, lineWidth),
      ..._buildItemsComanda(generator, pedido.items),
      ..._buildFooterComanda(generator, pedido),
    ];

    final conectado = await _conexion.ensureConnected();
    if (!conectado || forceError) {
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

  /// Imprime un ticket de cierre de caja en texto plano alineado a la izquierda.
  Future<bool> imprimirTicketCierre(
    String ticketText, {
    bool forceError = false,
  }) async {
    final conectado = await _conexion.ensureConnected();
    final prefs = await SharedPreferences.getInstance();
    final is80mm =
        (prefs.getString('thermal_paper_size') ?? '80').trim() == '80';
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
    final safeCodePage = ImpresionFormato.sanitizeCodePage(
      prefs.getString('thermal_code_page') ?? ImpresionFormato.forcedCodePage,
    );
    final bytes = <int>[
      ...generator.reset(),
      ...generator.setGlobalCodeTable(safeCodePage),
      ...generator.text(ticketText,
          styles: const PosStyles(align: PosAlign.left)),
      ...generator.feed(3),
      ...generator.cut(),
    ];

    if (!conectado || forceError) {
      await ColaImpresion.encolarImpresion(
        bytes: bytes,
        tipoComprobante: 'CIERRE',
        ventaId: '',
      );
      return false;
    }
    final result = await PrintBluetoothThermal.writeBytes(bytes)
        .timeout(const Duration(seconds: 8), onTimeout: () => false);
    if (!result) {
      await ColaImpresion.encolarImpresion(
        bytes: bytes,
        tipoComprobante: 'CIERRE',
        ventaId: '',
      );
    }
    return result;
  }

  /// Imprime un ticket corto para calibrar ancho, centrado y caracteres.
  Future<bool> imprimirPruebaCalibracion({bool forceError = false}) async {
    final conectado = await _conexion.ensureConnected();
    final prefs = await SharedPreferences.getInstance();
    final config = await ImpresionTicketSecciones.leerConfigNegocio(prefs);
    final is80mm =
        (prefs.getString('thermal_paper_size') ?? '80').trim() == '80';
    final lineWidth =
        is80mm ? ImpresionFormato.lineChars80 : ImpresionFormato.lineChars58;
    final codePage = ImpresionFormato.sanitizeCodePage(
      prefs.getString('thermal_code_page') ?? ImpresionFormato.forcedCodePage,
    );
    final bytes = await _buildBytesCalibracion(
      config: config,
      is80mm: is80mm,
      lineWidth: lineWidth,
      codePage: codePage,
    );

    if (!conectado || forceError) {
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
      await _conexion.intentarReconectar();
      if (await PrintBluetoothThermal.connectionStatus) {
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

  Future<List<int>> _buildBytesCalibracion({
    required ConfiguracionNegocio config,
    required bool is80mm,
    required int lineWidth,
    required String codePage,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator =
        Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
    return <int>[
      ...generator.reset(),
      ...generator.setGlobalCodeTable(codePage),
      ...ImpresionFormato.printCentered(
        generator,
        ImpresionFormato.normalizeForEscPos(config.nombre.toUpperCase()),
        bold: true,
        width: lineWidth,
      ),
      ...ImpresionFormato.printCentered(
        generator,
        'PRUEBA DE IMPRESION',
        bold: true,
        width: lineWidth,
      ),
      ...ImpresionFormato.printCentered(
        generator,
        '${is80mm ? "80" : "58"}mm  |  $codePage',
        width: lineWidth,
      ),
      ...generator.hr(ch: '-'),
      ...generator.text(ImpresionFormato.normalizeForEscPos(
        ImpresionFormato.lineJoin('|IZQUIERDA', 'DERECHA|', lineWidth),
      )),
      ...ImpresionFormato.printCentered(
        generator,
        'CENTRADO OK',
        width: lineWidth,
      ),
      ...generator.text(ImpresionFormato.normalizeForEscPos(
        '1234567890123456789012345678901234567890',
      )),
      ...generator.text(ImpresionFormato.normalizeForEscPos(
        ImpresionFormato.formatFechaTicket(DateTime.now()),
      )),
      ...generator.hr(ch: '-'),
      ...ImpresionFormato.printCentered(
        generator,
        'FIN DE PRUEBA',
        width: lineWidth,
      ),
      ...generator.feed(3),
      ...generator.cut(),
    ];
  }

  List<int> _buildHeaderComanda(
    Generator generator,
    Pedido pedido,
    ConfiguracionNegocio config,
    int lineWidth,
  ) {
    final bytes = <int>[
      ...ImpresionFormato.printCentered(
        generator,
        ImpresionFormato.normalizeForEscPos(config.nombre.toUpperCase()),
        bold: true,
        width: lineWidth,
      ),
      ...ImpresionFormato.printCentered(
          generator, 'COMANDA DE ALISTAMIENTO', bold: true),
      ...ImpresionFormato.printCentered(
          generator, 'PEDIDO ${pedido.codigoDisplay}', bold: true),
      ...generator.hr(ch: '='),
      ...generator.text(ImpresionFormato.normalizeForEscPos(
          'CLIENTE: ${pedido.clienteNombre}')),
    ];
    if (pedido.clienteTelefono != null && pedido.clienteTelefono!.isNotEmpty) {
      bytes.addAll(generator.text(ImpresionFormato.normalizeForEscPos(
          'TEL: ${pedido.clienteTelefono}')));
    }
    bytes.addAll(generator
        .text(ImpresionFormato.normalizeForEscPos('ORIGEN: ${pedido.origen}')));
    final fechaStr = DateFormat('dd/MM/yyyy HH:mm').format(pedido.createdAt);
    bytes.addAll(generator
        .text(ImpresionFormato.normalizeForEscPos('FECHA REG: $fechaStr')));
    if (pedido.expiraAt != null) {
      final expStr = DateFormat('HH:mm').format(pedido.expiraAt!);
      bytes.addAll(generator.text(
          ImpresionFormato.normalizeForEscPos('RESERVA HASTA: $expStr')));
    }
    bytes.addAll(generator.hr(ch: '-'));
    return bytes;
  }

  List<int> _buildItemsComanda(Generator generator, List<dynamic> items) {
    final bytes = <int>[
      ...generator.text(
          ImpresionFormato.normalizeForEscPos('CANT  PRODUCTO / DETALLE')),
      ...generator.hr(ch: '-'),
    ];
    for (final it in items) {
      final map = it is Map ? it : const {};
      final cant = map['cantidad'] ?? 1;
      final nom = map['nombre'] ?? map['name'] ?? 'Producto';
      bytes.addAll(
          generator.text(ImpresionFormato.normalizeForEscPos('$cant x $nom')));
    }
    bytes.addAll(generator.hr(ch: '-'));
    return bytes;
  }

  List<int> _buildFooterComanda(Generator generator, Pedido pedido) {
    final total = pedido.totalEstimado ?? pedido.totalLista;
    final bytes = <int>[
      ...generator.text(ImpresionFormato.normalizeForEscPos(
          'TOTAL REF: S/ ${total.toStringAsFixed(2)}')),
      ...generator.text(
          ImpresionFormato.normalizeForEscPos('ESTADO: ${pedido.estado}')),
    ];
    if (pedido.notas != null && pedido.notas!.isNotEmpty) {
      bytes.addAll(generator
          .text(ImpresionFormato.normalizeForEscPos('NOTAS: ${pedido.notas}')));
    }
    bytes.addAll(generator.feed(1));
    bytes.addAll(ImpresionFormato.printCentered(
        generator, '** SEPARAR MERCADERIA **', bold: true));
    bytes.addAll(generator.feed(3));
    bytes.addAll(generator.cut());
    return bytes;
  }
}
