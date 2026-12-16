import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/servicios/servicio_yape.dart';

void main() {
  group('ServicioYape.parsearNotificacionYape', () {
    test('parsea notificación estándar de Yape oficial', () {
      final ev = ServicioYape.parsearNotificacionYape(
        title: 'Yape!',
        text: 'Juan Perez te envió un pago por S/ 25.50',
        packageName: 'com.bcp.innovacxion.yapeapp',
      );
      expect(ev, isNotNull);
      expect(ev!.monto, 25.50);
      expect(ev.nombre, 'Juan Perez');
      expect(ev.origenApp, 'YAPE');
    });

    test('parsea notificación de Yape Audio con coma decimal', () {
      final ev = ServicioYape.parsearNotificacionYape(
        title: 'Yape Audio',
        text: 'Recibiste S/. 12,00 de Maria Lopez',
        packageName: 'com.yapeaudio.www.elchemo.com',
      );
      expect(ev, isNotNull);
      expect(ev!.monto, 12.0);
      expect(ev.origenApp, 'YAPE_AUDIO');
    });

    test('ignora notificaciones informativas sin monto de ingreso', () {
      final ev = ServicioYape.parsearNotificacionYape(
        title: 'Yape Audio',
        text: 'Servicio activo en segundo plano',
        packageName: 'com.yapeaudio.www.elchemo.com',
      );
      expect(ev, isNull);
    });
  });
}
