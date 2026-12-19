import 'package:intl/intl.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/servicios/sunat/generador_qr_sunat.dart';

/// Utilidades puras de formateo fiscal, texto en letras y QR para PDF.
class FormateadorPdf {
  FormateadorPdf._();

  static const List<String> _centenas = [
    '', 'CIENTO', 'DOSCIENTOS', 'TRESCIENTOS', 'CUATROCIENTOS',
    'QUINIENTOS', 'SEISCIENTOS', 'SETECIENTOS', 'OCHOCIENTOS', 'NOVECIENTOS',
  ];

  static const List<String> _especiales = [
    '', 'UNO', 'DOS', 'TRES', 'CUATRO', 'CINCO', 'SEIS', 'SIETE', 'OCHO',
    'NUEVE', 'DIEZ', 'ONCE', 'DOCE', 'TRECE', 'CATORCE', 'QUINCE',
    'DIECISÉIS', 'DIECISIETE', 'DIECIOCHO', 'DIECINUEVE', 'VEINTE',
    'VEINTIUNO', 'VEINTIDÓS', 'VEINTITRÉS', 'VEINTICUATRO', 'VEINTICINCO',
    'VEINTISÉIS', 'VEINTISIETE', 'VEINTIOCHO', 'VEINTINUEVE',
  ];

  static const List<String> _decenas = [
    '', '', '', 'TREINTA', 'CUARENTA', 'CINCUENTA',
    'SESENTA', 'SETENTA', 'OCHENTA', 'NOVENTA',
  ];

  /// Formatea el correlativo SUNAT al estándar `SERIE-00000008`.
  static String formatearCorrelativo(String correlativo) {
    final limpio = correlativo.trim().toUpperCase();
    final idx = limpio.indexOf('-');
    if (idx <= 0 || idx == limpio.length - 1) return limpio;
    final serie = limpio.substring(0, idx).trim();
    final numeroRaw = limpio.substring(idx + 1).trim();
    final numeroInt = int.tryParse(numeroRaw);
    if (numeroInt == null) return '$serie-$numeroRaw';
    return '$serie-${numeroInt.toString().padLeft(8, '0')}';
  }

  /// Convierte un monto en soles a su expresión legal (`SON: ... SOLES`).
  static String convertirMontoALetras(double monto) {
    final seguro = monto < 0 ? 0.0 : monto;
    final redondeado = CalculadorFiscal.redondear(seguro);
    final entero = redondeado.floor();
    final centavos = ((redondeado - entero) * 100).round().clamp(0, 99);
    final textoEntero = _enteroALetras(entero);
    final centavosStr = centavos.toString().padLeft(2, '0');
    return 'SON: $textoEntero CON $centavosStr/100 SOLES';
  }

  /// Normaliza la unidad de medida a un código compacto de hasta 8 caracteres.
  static String formatearUnidad(String? raw) {
    final clean = (raw ?? '').trim().toUpperCase();
    if (clean.isEmpty || clean == 'UNIDAD' || clean == 'UNIDADES') return 'UND';
    return clean.length > 8 ? clean.substring(0, 8) : clean;
  }

  /// Formatea el método de pago legible para el comprobante.
  static String formatearMetodoPago(String? metodo) {
    final clean = (metodo ?? '').trim().toUpperCase();
    if (clean.isEmpty) return 'CONTADO';
    return clean.replaceAll('_', ' ');
  }

  /// Resuelve el contenido del código QR según tipo de comprobante.
  static String resolverCadenaQr({
    required String? qrData,
    required bool esNotaVenta,
    required String rucEmisor,
    required String codigoTipoSunat,
    required String correlativoFormateado,
    required double total,
    required double igv,
    required DateTime fechaPeru,
    required String? dniRuc,
    required String? hashCpb,
  }) {
    if (qrData != null && qrData.trim().isNotEmpty) return qrData.trim();
    if (esNotaVenta) {
      final fechaIso = DateFormat('yyyy-MM-dd').format(fechaPeru);
      return 'BIPENC|NV|$correlativoFormateado|'
          '${total.toStringAsFixed(2)}|$fechaIso';
    }
    return _construirQrSunat(
      rucEmisor: rucEmisor,
      tipoDoc: codigoTipoSunat,
      correlativo: correlativoFormateado,
      total: total,
      igv: igv,
      fechaEmision: fechaPeru,
      hashCpb: hashCpb,
      dniRuc: dniRuc,
    );
  }

  static String _construirQrSunat({
    required String rucEmisor,
    required String tipoDoc,
    required String correlativo,
    required double total,
    required double igv,
    required DateTime fechaEmision,
    String? hashCpb,
    String? dniRuc,
  }) {
    final parts = correlativo.split('-');
    final serie = parts.isNotEmpty ? parts.first : 'B001';
    final numero = parts.length > 1 ? parts[1] : correlativo;
    final cleanDoc = (dniRuc ?? '').trim();
    final tipoDocId = cleanDoc.length == 11
        ? '6'
        : (cleanDoc.length == 8 ? '1' : '0');

    return GeneradorQrSunat.construirCadena(
      rucEmisor: rucEmisor,
      tipoComprobante: tipoDoc,
      serie: serie,
      correlativo: numero,
      totalIgv: igv,
      totalVenta: total,
      fechaEmision: fechaEmision,
      tipoDocCliente: tipoDocId,
      numDocCliente: cleanDoc,
      hashDigest: hashCpb,
    );
  }

  static String _enteroALetras(int numero) {
    if (numero == 0) return 'CERO';
    if (numero >= 1000000) return _formatearMillones(numero);
    if (numero >= 1000) return _formatearMiles(numero);
    return _menorDeMil(numero);
  }

  static String _formatearMillones(int numero) {
    final millones = numero ~/ 1000000;
    final resto = numero % 1000000;
    final pref = millones == 1
        ? 'UN MILLÓN'
        : '${_enteroALetras(millones)} MILLONES';
    return resto == 0 ? pref : '$pref ${_enteroALetras(resto)}';
  }

  static String _formatearMiles(int numero) {
    final miles = numero ~/ 1000;
    final resto = numero % 1000;
    final pref = miles == 1 ? 'MIL' : '${_menorDeMil(miles)} MIL';
    return resto == 0 ? pref : '$pref ${_menorDeMil(resto)}';
  }

  static String _menorDeMil(int n) {
    if (n == 100) return 'CIEN';
    final c = n ~/ 100;
    final resto = n % 100;
    if (c == 0) return _menorDeCien(resto);
    return resto == 0 ? _centenas[c] : '${_centenas[c]} ${_menorDeCien(resto)}';
  }

  static String _menorDeCien(int n) {
    if (n < 30) return _especiales[n];
    final d = n ~/ 10;
    final u = n % 10;
    return u == 0 ? _decenas[d] : '${_decenas[d]} Y ${_especiales[u]}';
  }
}
