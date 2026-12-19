import 'package:shared_preferences/shared_preferences.dart';

/// Utilidad para generar códigos QR EMVCo dinámicos de Yape/Plin con monto exacto.
abstract final class YapeQrHelper {
  static const String _prefKey = 'yape_qr_base_v1';

  /// Obtiene la cadena EMVCo base configurada para Yape/Plin, o `null` si falta.
  static Future<String?> obtenerQrBase() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey)?.trim() ?? '';
    return raw.isEmpty ? null : raw;
  }

  /// Guarda la cadena EMVCo base escaneada del QR estático de Yape/Plin.
  static Future<void> guardarQrBase(String raw) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, raw.trim());
  }

  /// Inyecta monto dinámico (`tag 01 = 12`, `tag 54 = monto`) y recalcula `CRC16`.
  static String construirQrDinamico(String baseQr, double monto) {
    final clean = baseQr.trim();
    if (!clean.startsWith('000201') || monto <= 0) return clean;
    final tags = _parseTlv(clean);
    if (tags.isEmpty) return clean;

    final updated = <String, String>{};
    for (final entry in tags.entries) {
      if (entry.key == '63') continue;
      updated[entry.key] = entry.value;
    }
    updated['01'] = '12';
    updated['54'] = monto.toStringAsFixed(2);

    final orderedKeys = updated.keys.toList()..sort();
    final sb = StringBuffer();
    for (final tag in orderedKeys) {
      final val = updated[tag]!;
      final len = val.length.toString().padLeft(2, '0');
      sb.write('$tag$len$val');
    }
    final payloadSinCrc = '${sb.toString()}6304';
    return '$payloadSinCrc${_crc16Ccitt(payloadSinCrc)}';
  }

  static Map<String, String> _parseTlv(String raw) {
    final out = <String, String>{};
    var idx = 0;
    while (idx + 4 <= raw.length) {
      final tag = raw.substring(idx, idx + 2);
      final len = int.tryParse(raw.substring(idx + 2, idx + 4));
      if (len == null || len < 0 || idx + 4 + len > raw.length) return {};
      out[tag] = raw.substring(idx + 4, idx + 4 + len);
      idx += 4 + len;
    }
    return idx == raw.length ? out : {};
  }

  static String _crc16Ccitt(String input) {
    var crc = 0xFFFF;
    for (final code in input.codeUnits) {
      crc ^= (code & 0xFF) << 8;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 0x8000) != 0 ? ((crc << 1) ^ 0x1021) : (crc << 1);
        crc &= 0xFFFF;
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }
}
