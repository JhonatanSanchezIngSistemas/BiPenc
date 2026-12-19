import 'dart:async';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/utilidades/alias.dart';
import 'package:bipenc/utilidades/registro_app.dart';

import 'impresion/impresion_conexion.dart';
import 'impresion/impresion_documentos_aux.dart';
import 'impresion/impresion_formato.dart';
import 'impresion/impresion_imagen.dart';
import 'impresion/impresion_preview.dart';
import 'impresion/impresion_tickets.dart';

/// Fachada Singleton para impresion termica Bluetooth, imagenes y tickets.
class ServicioImpresion {
  static final ServicioImpresion _instance = ServicioImpresion._();

  /// Retorna la instancia unica de [ServicioImpresion].
  factory ServicioImpresion() => _instance;

  ServicioImpresion._() {
    _conexion.initAutoConnect();
  }

  final ImpresionConexion _conexion = ImpresionConexion();
  late final ImpresionImagen _imagen = ImpresionImagen(_conexion);
  late final ImpresionTickets _tickets = ImpresionTickets(
    conexion: _conexion,
    imagen: _imagen,
  );
  late final ImpresionDocumentosAux _documentosAux =
      ImpresionDocumentosAux(_conexion);

  /// Flujo reactivo que notifica cambios de conexion Bluetooth.
  Stream<bool> get connectionStream => _conexion.connectionStream;

  /// Indica si la impresora Bluetooth esta conectada actualmente.
  bool get estaConectado => _conexion.estaConectado;

  /// Bandera de depuracion para simular fallos y forzar encolado.
  static bool debugForceError = false;

  /// Solicita permisos y activacion de Bluetooth al sistema operativo.
  Future<bool> solicitarActivarBluetooth({
    bool soloSiNoPreguntado = false,
    bool abrirAjustesSiBloqueado = false,
  }) =>
      _conexion.solicitarActivarBluetooth(
        soloSiNoPreguntado: soloSiNoPreguntado,
        abrirAjustesSiBloqueado: abrirAjustesSiBloqueado,
      );

  /// Intenta reconectar con la impresora Bluetooth configurada.
  Future<void> intentarReconectar() => _conexion.intentarReconectar();

  /// Detiene los temporizadores de reconexión sin cerrar el stream de estado.
  void detenerWatchdog() => _conexion.detenerWatchdog();

  /// Libera los recursos activos del gestor de conexion Bluetooth.
  void dispose() => _conexion.dispose();

  /// Pre-genera y cachea los bytes ESC/POS del isotipo centrado.
  Future<List<int>?> generarBytesLogo(
    Generator generator, {
    required bool is80mm,
  }) =>
      _imagen.generarBytesLogo(generator, is80mm: is80mm);

  /// Convierte un logo local a PNG monocromo con dithering Floyd-Steinberg.
  Future<List<int>?> logoMonocromo(String path) => _imagen.logoMonocromo(path);

  /// Imprime una imagen (ruta local o URL HTTP) en la impresora termica BT.
  Future<bool> imprimirImagenLista(String pathOrUrl) =>
      _imagen.imprimirImagenLista(pathOrUrl);

  /// Imprime una comanda fisica de alistamiento y picking para un [pedido].
  Future<bool> imprimirComandaAlistamiento(Pedido pedido) =>
      _documentosAux.imprimirComandaAlistamiento(
        pedido,
        forceError: debugForceError,
      );

  /// Imprime un ticket de cortesia usando el estado actual de caja.
  Future<bool> imprimirTicketCortesia(
    ProveedorCaja estadoPos, {
    double ahorroMayorista = 0.0,
  }) =>
      _tickets.imprimirTicketCortesia(
        estadoPos,
        ahorroMayorista: ahorroMayorista,
        forceError: debugForceError,
      );

  /// Imprime un comprobante formal (boleta, factura o nota de venta) con QR.
  /// Si se indica [vendedorOverride], se usa en lugar del usuario autenticado
  /// actual (esencial al reimprimir ventas hechas por otro cajero/vendedor).
  Future<bool> imprimirComprobante(
    Venta venta, {
    String turnoEstado = 'Abierto',
    String? vendedorOverride,
  }) =>
      _tickets.imprimirComprobante(
        venta,
        turnoEstado: turnoEstado,
        vendedorOverride: vendedorOverride,
        obtenerAliasVendedor: obtenerAliasVendedor,
        forceError: debugForceError,
      );

  /// Construye y transmite un ticket de venta completo con logo y QR nativo.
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
  }) =>
      _tickets.imprimirVenta(
        items: items,
        total: total,
        ahorroMayorista: ahorroMayorista,
        correlativo: correlativo,
        cliente: cliente,
        dniRuc: dniRuc,
        tipo: tipo,
        vendedor: vendedor,
        turnoEstado: turnoEstado,
        ventaId: ventaId,
        metodoPago: metodoPago,
        montoRecibido: montoRecibido,
        vuelto: vuelto,
        subtotalSinIgv: subtotalSinIgv,
        igvValue: igvValue,
        tasaIgv: tasaIgv,
        fechaVenta: fechaVenta,
        incluirQr: incluirQr,
        hashCpb: hashCpb,
        forceError: debugForceError,
      );

  /// Imprime el ticket de cierre de caja en texto plano.
  Future<bool> imprimirTicketCierre(String ticketText) =>
      _documentosAux.imprimirTicketCierre(
        ticketText,
        forceError: debugForceError,
      );

  /// Imprime un ticket corto para calibrar ancho, centrado y caracteres.
  Future<bool> imprimirPruebaCalibracion() =>
      _documentosAux.imprimirPruebaCalibracion(forceError: debugForceError);

  /// Obtiene el alias o nombre visible del vendedor autenticado en Supabase.
  static Future<String> obtenerAliasVendedor() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return 'SISTEMA';
      final response = await Supabase.instance.client
          .from('perfiles')
          .select('alias, nombre')
          .eq('id', user.id)
          .maybeSingle();
      if (response != null) {
        final nombre = response['nombre'] as String?;
        final alias = response['alias'] as String?;
        final base = (nombre != null && nombre.trim().isNotEmpty)
            ? nombre
            : (alias ?? user.email?.split('@').first);
        return Alias.primerNombre(base, fallback: 'Vendedor');
      }
      return Alias.primerNombre(
        user.email?.split('@').first,
        fallback: 'Vendedor',
      );
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo obtener alias vendedor',
        tag: 'PRINT',
        error: e,
        stackTrace: st,
      );
      return 'VENDEDOR';
    }
  }

  /// Normaliza texto UTF-8 a ASCII imprimible compatible con ESC/POS.
  static String normalizeForEscPos(String input) =>
      ImpresionFormato.normalizeForEscPos(input);

  /// Formatea [fecha] como `dd/MM/yyyy HH:mm` para tickets.
  @visibleForTesting
  static String formatFechaTicket(DateTime fecha) =>
      ImpresionFormato.formatFechaTicket(fecha);

  /// Genera una vista previa textual de ticket para pruebas unitarias.
  @visibleForTesting
  static String buildTicketPreview({
    required List<ItemCarrito> items,
    required double total,
    required String serie,
    String? correlativo,
    String? cliente,
    String? dniRuc,
    String tipo = 'TICKET',
    String? vendedor,
    String turnoEstado = 'Abierto',
    String? metodoPago,
    double? montoRecibido,
    double? vuelto,
    double? subtotalSinIgv,
    double? igvValue,
    double tasaIgv = 0.18,
    DateTime? fechaVenta,
  }) =>
      ImpresionPreview.buildTicketPreview(
        items: items,
        total: total,
        serie: serie,
        correlativo: correlativo,
        cliente: cliente,
        dniRuc: dniRuc,
        tipo: tipo,
        vendedor: vendedor,
        turnoEstado: turnoEstado,
        metodoPago: metodoPago,
        montoRecibido: montoRecibido,
        vuelto: vuelto,
        subtotalSinIgv: subtotalSinIgv,
        igvValue: igvValue,
        tasaIgv: tasaIgv,
        fechaVenta: fechaVenta,
      );

  /// Wrapper publico para renderizar vista previa detallada identica al ticket termico.
  static String renderTicketDetallado({
    required ConfiguracionNegocio config,
    required List<ItemCarrito> items,
    required double total,
    required String serie,
    String? correlativo,
    String? cliente,
    String? dniRuc,
    String tipo = 'TICKET',
    String? vendedor,
    String? metodoPago,
    double? montoRecibido,
    double? vuelto,
    double? subtotalSinIgv,
    double? igvValue,
    double tasaIgv = 0.18,
    DateTime? fechaVenta,
    bool is80mm = true,
    bool tieneHashSunat = false,
    String terminosPref = '',
  }) =>
      ImpresionPreview.renderTicketDetallado(
        config: config,
        items: items,
        total: total,
        serie: serie,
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
        fechaVenta: fechaVenta,
        is80mm: is80mm,
        tieneHashSunat: tieneHashSunat,
        terminosPref: terminosPref,
      );

  /// Wrapper publico para renderizar vista previa de ticket fuera de tests.
  static String renderTicketPreview({
    required List<ItemCarrito> items,
    required double total,
    required String serie,
    String? correlativo,
    String? cliente,
    String? dniRuc,
    String tipo = 'TICKET',
    String? vendedor,
    String turnoEstado = 'Abierto',
    String? metodoPago,
    double? montoRecibido,
    double? vuelto,
    double? subtotalSinIgv,
    double? igvValue,
    double tasaIgv = 0.18,
    DateTime? fechaVenta,
  }) =>
      buildTicketPreview(
        items: items,
        total: total,
        serie: serie,
        correlativo: correlativo,
        cliente: cliente,
        dniRuc: dniRuc,
        tipo: tipo,
        vendedor: vendedor,
        turnoEstado: turnoEstado,
        metodoPago: metodoPago,
        montoRecibido: montoRecibido,
        vuelto: vuelto,
        subtotalSinIgv: subtotalSinIgv,
        igvValue: igvValue,
        tasaIgv: tasaIgv,
        fechaVenta: fechaVenta,
      );

  /// Construye lineas de vista previa de un item para pruebas de ancho.
  @visibleForTesting
  static List<String> buildItemPreviewLines({
    required String nombre,
    required int cantidad,
    required double precioUnitario,
    required double subtotal,
    required int lineWidth,
    required bool is80mm,
  }) =>
      ImpresionFormato.buildItemPreviewLines(
        nombre: nombre,
        cantidad: cantidad,
        precioUnitario: precioUnitario,
        subtotal: subtotal,
        lineWidth: lineWidth,
        is80mm: is80mm,
      );

  /// Empaqueta una imagen monocroma en comandos ESC/POS `GS v 0`.
  @visibleForTesting
  static List<int> empaquetarGsV0(img.Image mono) =>
      ImpresionImagen.empaquetarGsV0(mono);

  /// Envuelve texto normalizado al ancho maximo permitido en el ticket.
  @visibleForTesting
  static List<String> wrapForTicket(String text, int width) =>
      ImpresionFormato.wrapText(
        ImpresionFormato.normalizeForEscPos(text),
        width,
      );
}
