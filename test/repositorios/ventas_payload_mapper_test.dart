import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/repositorios/remoto/ventas_payload_mapper.dart';

void main() {
  group('VentasPayloadMapper.buildVentaPayloadV2', () {
    test('serializa fecha y client_created_at en UTC con sufijo Z sin desfase', () {
      final fechaLocal = DateTime(2026, 12, 18, 14, 35, 22, 123);
      final fechaUtcEsperada = fechaLocal.toUtc().toIso8601String();

      final venta = Venta(
        id: 'B001-00001',
        correlativo: 'B001-00001',
        serie: 'B001',
        fecha: fechaLocal,
        tipoComprobante: TipoComprobante.boleta,
        documentoCliente: '00000000',
        operacionGravada: 10.0,
        igv: 1.8,
        total: 11.8,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 20.0,
        vuelto: 8.2,
        items: const [],
      );

      final payload = VentasPayloadMapper.buildVentaPayloadV2(venta);

      expect(payload['fecha'], equals(fechaUtcEsperada));
      expect(payload['client_created_at'], equals(fechaUtcEsperada));
      expect((payload['fecha'] as String).endsWith('Z'), isTrue);
      expect((payload['client_created_at'] as String).endsWith('Z'), isTrue);
      expect(DateTime.parse(payload['fecha'] as String).isUtc, isTrue);
      expect(
        DateTime.parse(payload['fecha'] as String),
        equals(fechaLocal.toUtc()),
      );
    });

    test('mantiene la hora exacta cuando venta.fecha ya está en UTC', () {
      final fechaUtc = DateTime.utc(2026, 12, 18, 19, 5, 0);

      final venta = Venta(
        id: 'F001-00042',
        correlativo: 'F001-00042',
        serie: 'F001',
        fecha: fechaUtc,
        tipoComprobante: TipoComprobante.factura,
        documentoCliente: '20123456789',
        nombreCliente: 'EMPRESA PRUEBA SAC',
        operacionGravada: 100.0,
        igv: 18.0,
        total: 118.0,
        metodoPago: MetodoPago.yapePlin,
        montoRecibido: 118.0,
        vuelto: 0.0,
        items: const [],
      );

      final payload = VentasPayloadMapper.buildVentaPayloadV2(venta);

      expect(payload['fecha'], equals('2026-12-18T19:05:00.000Z'));
      expect(payload['client_created_at'], equals('2026-12-18T19:05:00.000Z'));
    });
  });
}
