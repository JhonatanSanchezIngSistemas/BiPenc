import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/datos/logica/calculador_fiscal.dart';

void main() {
  group('CalculadorFiscal Tests', () {
    test('Calcula subtotal y gravada correctamente con IGV 18%', () {
      const total = 118.0;
      final subtotal = CalculadorFiscal.calcularSubtotal(total);
      final igv = CalculadorFiscal.calcularIgv(total);

      expect(subtotal, equals(100.0));
      expect(igv, equals(18.0));
    });

    test('Desglose fiscal retorna suma consistente igual al total', () {
      const total = 50.0;
      final desglose = CalculadorFiscal.desglosar(total);

      expect(desglose.operacionGravada, equals(42.37));
      expect(desglose.igv, equals(7.63));
      expect(desglose.total, equals(50.0));
      expect(desglose.operacionGravada + desglose.igv, equals(desglose.total));
    });

    test('Manejo de ceros y montos negativos retorna 0.0 defensivo', () {
      expect(CalculadorFiscal.calcularSubtotal(0.0), equals(0.0));
      expect(CalculadorFiscal.calcularIgv(0.0), equals(0.0));
      expect(CalculadorFiscal.calcularSubtotal(-10.0), equals(0.0));
      expect(CalculadorFiscal.calcularIgv(-10.0), equals(0.0));
    });

    test('Calcula vuelto correctamente', () {
      final vuelto = CalculadorFiscal.calcularVuelto(
        total: 35.50,
        montoRecibido: 50.0,
      );
      expect(vuelto, equals(14.50));

      // Monto insuficiente retorna 0.0
      final vueltoInsuficiente = CalculadorFiscal.calcularVuelto(
        total: 100.0,
        montoRecibido: 50.0,
      );
      expect(vueltoInsuficiente, equals(0.0));
    });

    test('Redondeo bancario a 2 decimales', () {
      expect(CalculadorFiscal.redondear(10.555), equals(10.56));
      expect(CalculadorFiscal.redondear(10.554), equals(10.55));
      expect(CalculadorFiscal.redondear(10.0), equals(10.0));
    });
  });
}
