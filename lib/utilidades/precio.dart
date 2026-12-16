class MotorPrecio {
  /// Redondea al superior más cercano (monedas de 10 céntimos) evitando deriva IEEE-754.
  static double ceilingTotal(double total) {
    final centimos = (total * 100).round();
    return ((centimos + 9) ~/ 10) / 10.0;
  }
}
