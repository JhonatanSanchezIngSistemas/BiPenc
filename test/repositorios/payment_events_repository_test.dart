import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/repositorios/remoto/payment_events_repository.dart';
import 'package:bipenc/servicios/servicio_yape.dart';

void main() {
  group('PaymentEventsRepository validations', () {
    test('matches payment and sale amounts to exact cents', () {
      expect(
        SupabasePaymentEventsRepository.montosCoinciden(25.50, 25.5),
        isTrue,
      );
      expect(
        SupabasePaymentEventsRepository.montosCoinciden(25.50, 25.51),
        isFalse,
      );
      expect(
        SupabasePaymentEventsRepository.montosCoinciden(null, null),
        isFalse,
      );
    });

    test('only accepts active Yape or Plin sales', () {
      expect(
        SupabasePaymentEventsRepository.esVentaYapePlin({
          'metodo_pago': 'YAPE',
          'anulado': false,
        }),
        isTrue,
      );
      expect(
        SupabasePaymentEventsRepository.esVentaYapePlin({
          'metodo_pago': 'EFECTIVO',
          'anulado': false,
        }),
        isFalse,
      );
      expect(
        SupabasePaymentEventsRepository.esVentaYapePlin({
          'metodo_pago': 'PLIN',
          'anulado': true,
        }),
        isFalse,
      );
    });

    test('requires method and exact amount when matching an event to a sale',
        () {
      final event = {'monto': 18.75};
      expect(
        ServicioYape.paymentEventMatchesSale(event, {
          'metodo_pago': 'YAPE',
          'total': 18.75,
          'anulado': false,
        }),
        isTrue,
      );
      expect(
        ServicioYape.paymentEventMatchesSale(event, {
          'metodo_pago': 'PLIN',
          'total': 18.74,
          'anulado': false,
        }),
        isFalse,
      );
    });
  });
}
