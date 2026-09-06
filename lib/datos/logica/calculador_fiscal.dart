/// Módulo de cálculo matemático y fiscal de comprobantes de pago de BiPenc.
/// Centraliza la aplicación de tasas impositivas (IGV 18%) y redondeo bancario.
class CalculadorFiscal {
  CalculadorFiscal._();

  /// Tasa impositiva oficial en Perú (18%)
  static const double tasaIgv = 0.18;

  /// Calcula la base imponible (operación gravada) a partir del total con IGV incluido.
  /// Fórmula SUNAT: Subtotal = Total / (1 + Tasa)
  static double calcularSubtotal(double totalConIgv) {
    if (totalConIgv <= 0) return 0.0;
    return redondear(totalConIgv / (1.0 + tasaIgv));
  }

  /// Calcula el monto del IGV a partir del total con IGV incluido.
  /// Fórmula SUNAT: IGV = Total - Subtotal
  static double calcularIgv(double totalConIgv) {
    if (totalConIgv <= 0) return 0.0;
    final subtotal = calcularSubtotal(totalConIgv);
    return redondear(totalConIgv - subtotal);
  }

  /// Desglosa un monto total en sus componentes fiscales exactos:
  /// Retorna un record con `(operacionGravada, igv, total)`.
  static ({double operacionGravada, double igv, double total}) desglosar(
      double totalConIgv) {
    final gravada = calcularSubtotal(totalConIgv);
    final montoIgv = redondear(totalConIgv - gravada);
    final totalFinal = redondear(gravada + montoIgv);
    return (
      operacionGravada: gravada,
      igv: montoIgv,
      total: totalFinal,
    );
  }

  /// Redondea un valor numérico a 2 decimales según estándar bancario.
  static double redondear(double valor) {
    return (valor * 100).roundToDouble() / 100.0;
  }

  /// Calcula el vuelto exacto a entregar al cliente.
  static double calcularVuelto({
    required double total,
    required double montoRecibido,
  }) {
    if (montoRecibido < total) return 0.0;
    return redondear(montoRecibido - total);
  }
}
