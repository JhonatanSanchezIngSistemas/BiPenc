import 'package:bipenc/modulos/reportes/logica/boletas_consulta_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BoletasConsultaHelper.extraerCorrelativoEscaneado', () {
    test('extrae un correlativo de un QR SUNAT', () {
      expect(
        BoletasConsultaHelper.extraerCorrelativoEscaneado(
          '20539028121|03|B001|00042|2026-12-19|S/ 24.00',
        ),
        'B001-00042',
      );
    });

    test('acepta lectura con espacio y normaliza mayúsculas', () {
      expect(
        BoletasConsultaHelper.extraerCorrelativoEscaneado('nv01 000123'),
        'NV01-000123',
      );
    });

    test('rechaza payloads sin serie y correlativo', () {
      expect(
        BoletasConsultaHelper.extraerCorrelativoEscaneado('solo un código'),
        isNull,
      );
    });
  });
}
