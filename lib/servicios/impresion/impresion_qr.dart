import 'dart:convert';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:intl/intl.dart';
import 'package:bipenc/servicios/sunat/generador_qr_sunat.dart';
import 'package:bipenc/utilidades/registro_app.dart';

import 'impresion_formato.dart';

/// Generador de contenido y comandos ESC/POS nativos para codigos QR.
class ImpresionQr {
  ImpresionQr._();

  /// Construye la cadena oficial de 10 campos requerida por SUNAT.
  static String generarContenidoSunat({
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

  /// Genera QR nativo ESC/POS (`GS ( k`, Modelo 2, nivel M) centrado.
  static List<int> generarQrNativoCentrado(
    String dataStr, {
    int moduleSize = 6,
  }) {
    final data = utf8.encode(dataStr);
    final pLen = data.length + 3;
    final pL = pLen & 0xFF;
    final pH = (pLen >> 8) & 0xFF;
    return <int>[
      0x1B, 0x61, 0x01,
      0x1D, 0x28, 0x6B, 0x04, 0x00, 0x31, 0x41, 0x32, 0x00,
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x43, moduleSize.clamp(3, 8),
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x45, 0x31,
      0x1D, 0x28, 0x6B, pL, pH, 0x31, 0x50, 0x30,
      ...data,
      0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30,
      0x1B, 0x61, 0x00,
    ];
  }

  /// Construye el bloque QR completo (titulo centrado + codigo nativo) para venta.
  static List<int> construirBloqueQrVenta({
    required Generator generator,
    required bool incluirQr,
    required bool esNotaVenta,
    required bool esFactura,
    required bool tieneHashSunat,
    required bool is80mm,
    required int rawWidth,
    required String ruc,
    required String? correlativo,
    required double total,
    required double igvCalc,
    required DateTime fecha,
    required String? dniRuc,
    required String? hashCpb,
  }) {
    if (!incluirQr || correlativo == null || correlativo.isEmpty) {
      return const <int>[];
    }
    try {
      final contenido = _resolverQrVenta(
        esNotaVenta: esNotaVenta,
        esFactura: esFactura,
        tieneHashSunat: tieneHashSunat,
        ruc: ruc,
        correlativo: correlativo,
        total: total,
        igvCalc: igvCalc,
        fecha: fecha,
        dniRuc: dniRuc,
        hashCpb: hashCpb,
      );
      if (contenido == null) return const <int>[];
      return <int>[
        ...generator.feed(1),
        ...ImpresionFormato.rawCentered(contenido.$2, width: rawWidth),
        ...generarQrNativoCentrado(contenido.$1, moduleSize: is80mm ? 6 : 5),
        ...generator.feed(1),
      ];
    } catch (e, st) {
      RegistroApp.warn(
        'Error generando QR',
        tag: 'PRINT',
        error: e,
        stackTrace: st,
      );
      return const <int>[];
    }
  }

  static (String, String)? _resolverQrVenta({
    required bool esNotaVenta,
    required bool esFactura,
    required bool tieneHashSunat,
    required String ruc,
    required String correlativo,
    required double total,
    required double igvCalc,
    required DateTime fecha,
    required String? dniRuc,
    required String? hashCpb,
  }) {
    if (esNotaVenta) {
      final fechaIso = DateFormat('yyyy-MM-dd').format(fecha);
      return (
        'BIPENC|NV|$correlativo|${total.toStringAsFixed(2)}|$fechaIso',
        'QR Interno (Control de Tienda)',
      );
    }
    if (!correlativo.contains('-')) return null;
    final parts = correlativo.split('-');
    final qrContent = generarContenidoSunat(
      ruc: ruc,
      tipoDoc: esFactura ? '01' : '03',
      serie: parts.first,
      correlativo: parts.last,
      total: total,
      igv: igvCalc,
      fechaEmision: fecha,
      dniRuc: dniRuc,
      hashCpb: hashCpb,
    );
    final titulo = tieneHashSunat
        ? 'Escanea el QR (Valida en SUNAT)'
        : 'QR Referencial (Pendiente SUNAT)';
    return (qrContent, titulo);
  }
}
