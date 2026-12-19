import 'package:bipenc/servicios/servicio_yape.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ServicioYape.parsearNotificacionYape', () {
    test('parsea Yape real con asterisco y código de seguridad', () {
      final ev = ServicioYape.parsearNotificacionYape(
        title: 'Confirmación de Pago',
        text: 'Jesus Hua* te envió un pago por S/ 4. El cód. de seguridad es: 364',
        bigText:
            'Jesus Hua* te envió un pago por S/ 4. El cód. de seguridad es: 364',
        packageName: 'com.bcp.innovacxion.yapeapp',
      );
      expect(ev, isNotNull);
      expect(ev!.nombre, 'Jesus Hua*');
      expect(ev.monto, 4.0);
      expect(ev.origenApp, 'YAPE');
      expect(ev.codigoSeguridad, '364');
    });

    test('parsea Yape interoperable con prefijo Yape!', () {
      final ev = ServicioYape.parsearNotificacionYape(
        title: 'Yape',
        text: 'Yape! Kiara Karina nevenka Rivera Garcia te envió un pago por S/ 13.4',
        packageName: 'com.bcp.innovacxion.yapeapp',
      );
      expect(ev, isNotNull);
      expect(ev!.nombre, 'Kiara Karina nevenka Rivera Garcia');
      expect(ev.monto, 13.4);
      expect(ev.codigoSeguridad, isNull);
    });

    test('parsea Plin Interbank con verbo te plineó', () {
      final ev = ServicioYape.parsearNotificacionYape(
        title: 'Plin',
        text: 'Martha Vilchez te plineó S/25.00',
        packageName: 'pe.com.interbank.mobilebanking',
      );
      expect(ev, isNotNull);
      expect(ev!.nombre, 'Martha Vilchez');
      expect(ev.monto, 25.0);
      expect(ev.origenApp, 'PLIN');
    });

    test('descarta notificaciones promocionales sin ingreso', () {
      final ev = ServicioYape.parsearNotificacionYape(
        title: '¡Aprovecha hoy!',
        text: 'Pide tu crédito Yape desde S/ 100 al instante',
        packageName: 'com.bcp.innovacxion.yapeapp',
      );
      expect(ev, isNull);
    });
  });
}
