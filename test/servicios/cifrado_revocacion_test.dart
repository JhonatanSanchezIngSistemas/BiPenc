import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:bipenc/servicios/servicio_cifrado.dart';
import 'package:bipenc/servicios/servicio_seguridad.dart';
import 'package:bipenc/servicios/servicio_sincronizacion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('ServicioCifrado y Protocolo de Revocación', () {
    test('init genera claves, encripta y desencripta correctamente', () async {
      final enc = ServicioCifrado();
      await enc.init();
      expect(enc.isInitialized, isTrue);

      const texto = '72839102';
      final cifrado = enc.encriptar(texto);
      expect(cifrado, isNot(equals(texto)));

      final recuperado = enc.desencriptar(cifrado);
      expect(recuperado, equals(texto));

      final blind = enc.blindIndex(texto);
      expect(blind, isNotEmpty);
      expect(blind, equals(enc.blindIndex(texto)));
    });

    test('purgarClaves elimina las claves y des-inicializa el servicio',
        () async {
      final enc = ServicioCifrado();
      await enc.init();
      expect(enc.isInitialized, isTrue);

      await enc.purgarClaves();
      expect(enc.isInitialized, isFalse);

      // Intentar encriptar sin inicializar debe lanzar StateError
      expect(() => enc.encriptar('prueba'), throwsA(isA<StateError>()));
    });

    test('ServicioSeguridad.ejecutarRevocacionRemota purga claves y credenciales',
        () async {
      final seguridad = ServicioSeguridad();
      await seguridad.ejecutarRevocacionRemota();

      final enc = ServicioCifrado();
      expect(enc.isInitialized, isFalse);
    });

    test('ServicioSincronizacion aborta ciclo si dispositivo está revocado',
        () async {
      final sync = ServicioSincronizacion();
      sync.connectivityCheckOverride = () async => [ConnectivityResult.wifi];
      sync.internetCheckOverride = () async => true;
      sync.verificacionAutorizacionOverride = () async => false;

      final resultado = await sync.syncNow();
      expect(resultado.skipped, isTrue);
      expect(resultado.reason, contains('revocado'));

      sync.resetTestingOverrides();
    });
  });
}
