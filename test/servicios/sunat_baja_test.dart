import 'package:bipenc/servicios/sunat/servicio_sunat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ResultadoBajaSunat', () {
    test('parsea respuesta aceptada de comunicar-baja correctamente', () {
      final res = ResultadoBajaSunat.fromMap({
        'ok': true,
        'identificador_ra': 'RA-20261217-1',
        'ticket_sunat': '500000512370679',
        'estado_sunat': 'ACEPTADO',
        'sunat_description': 'La Comunicacion de baja RA-20261217-1 ha sido aceptada',
      });

      expect(res.ok, isTrue);
      expect(res.identificadorRa, 'RA-20261217-1');
      expect(res.ticket, '500000512370679');
      expect(res.estadoSunat, 'aceptado');
      expect(res.descripcion, contains('aceptada'));
      expect(res.error, isNull);
    });

    test('parsea respuesta pendiente con clave ticket alternativa', () {
      final res = ResultadoBajaSunat.fromMap({
        'identificador_ra': 'RA-20261217-2',
        'ticket': '500000512370999',
        'estado_sunat': 'pendiente',
        'descripcion': 'En proceso en SUNAT',
      });

      expect(res.ok, isTrue);
      expect(res.identificadorRa, 'RA-20261217-2');
      expect(res.ticket, '500000512370999');
      expect(res.estadoSunat, 'pendiente');
      expect(res.descripcion, 'En proceso en SUNAT');
      expect(res.error, isNull);
    });

    test('marca ok=false cuando hay error o estado rechazado', () {
      final resError = ResultadoBajaSunat.fromMap({
        'error': 'Factura fuera de plazo de 7 días para RA',
      });
      expect(resError.ok, isFalse);
      expect(resError.estadoSunat, 'error');
      expect(resError.error, contains('7 días'));

      final resRechazado = ResultadoBajaSunat.fromMap({
        'identificador_ra': 'RA-20261217-3',
        'estado_sunat': 'rechazado',
        'sunat_description': 'Comprobante ya fue dado de baja',
      });
      expect(resRechazado.ok, isFalse);
      expect(resRechazado.estadoSunat, 'rechazado');
    });

    test('factory fallo crea resultado de error consistente', () {
      final res = ResultadoBajaSunat.fallo('Error de prueba');
      expect(res.ok, isFalse);
      expect(res.estadoSunat, 'error');
      expect(res.error, 'Error de prueba');
      expect(res.identificadorRa, isNull);
      expect(res.ticket, isNull);
    });
  });

  group('ServicioSunat validaciones de entrada (sin red)', () {
    test('rechaza correlativo vacío antes de invocar red', () async {
      final res = await ServicioSunat().comunicarBajaSunat(
        correlativo: '   ',
        motivo: 'Error en monto facturado',
      );

      expect(res.ok, isFalse);
      expect(res.estadoSunat, 'error');
      expect(res.error, contains('correlativo'));
    });

    test('rechaza motivo vacío antes de invocar red', () async {
      final res = await ServicioSunat().comunicarBajaSunat(
        correlativo: 'F001-00001',
        motivo: '   ',
      );

      expect(res.ok, isFalse);
      expect(res.estadoSunat, 'error');
      expect(res.error, contains('motivo'));
    });

    test('rechaza motivo demasiado corto antes de invocar red', () async {
      final res = await ServicioSunat().comunicarBajaSunat(
        correlativo: 'F001-00001',
        motivo: 'err',
      );

      expect(res.ok, isFalse);
      expect(res.estadoSunat, 'error');
      expect(res.error, contains('5 caracteres'));
    });

    test('consultarEstadoBajaSunat rechaza bajaId vacío antes de invocar red', () async {
      final res = await ServicioSunat().consultarEstadoBajaSunat(bajaId: ' ');

      expect(res.ok, isFalse);
      expect(res.estadoSunat, 'error');
      expect(res.error, contains('identificador'));
    });
  });
}
