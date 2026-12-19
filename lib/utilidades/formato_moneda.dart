import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Utilidades centralizadas de formato monetario (soles peruanos `S/`).
///
/// Unifica el prefijo `S/`, los separadores (`1,234.56`) y las cifras
/// tabulares (`tnum`) para alinear montos en listas, tablas y tickets.
abstract final class FormatoMoneda {
  static final NumberFormat _formatoNumero = NumberFormat('#,##0.00', 'en_US');

  /// Formatea [monto] como número decimal con separador de miles (`1,234.50`).
  ///
  /// Valores no finitos (`NaN`, `Infinity`) o `-0.00` se normalizan a `'0.00'`.
  static String numero(double monto) {
    if (!monto.isFinite) return '0.00';
    final normalizado = (monto * 100).round() == 0 ? 0.0 : monto;
    return _formatoNumero.format(normalizado);
  }

  /// Formatea [monto] en soles peruanos con prefijo estándar `S/` (`S/ 1,234.50`).
  ///
  /// Los montos negativos se presentan como `'-S/ 12.50'`.
  static String soles(double monto) {
    if (!monto.isFinite) return 'S/ 0.00';
    final esNegativo = (monto * 100).round() < 0;
    final texto = numero(monto.abs());
    return esNegativo ? '-S/ $texto' : 'S/ $texto';
  }

  /// Retorna [base] (o un [TextStyle] vacío) con cifras tabulares (`tnum`).
  ///
  /// Preserva otras `fontFeatures` existentes sin duplicar `tnum`.
  static TextStyle estiloTabular([TextStyle? base]) {
    final estilo = base ?? const TextStyle();
    final existentes = estilo.fontFeatures ?? const <FontFeature>[];
    if (existentes.any((f) => f.feature == 'tnum')) return estilo;
    return estilo.copyWith(
      fontFeatures: [...existentes, const FontFeature.tabularFigures()],
    );
  }
}
