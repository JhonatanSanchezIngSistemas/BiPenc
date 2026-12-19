import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/servicios/supabase/servicio_empresa_remoto.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ConfiguracionNegocio y White-Label Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('defaultConfig devuelve datos oficiales de Exclusividades Jean Claudio', () {
      final config = ConfiguracionNegocio.defaultConfig();
      expect(config.nombre, equals('Exclusividades Jean Claudio'));
      expect(config.ruc, equals('20539028121'));
      expect(config.direccion, contains('Calle Alfonso Ugarte'));
      expect(config.telefono, equals('+51 979 657 330'));
      expect(config.mensajeDespedida, equals('Gracias por su preferencia'));
    });

    test('ServicioEmpresaSupabase sincronizarLocal persiste en SharedPreferences', () async {
      final perfil = BusinessProfile(
        id: '1',
        ruc: '20539028121',
        razonSocial: 'Exclusividades Jean Claudio E.I.R.L.',
        nombreComercial: 'Exclusividades Jean Claudio',
        direccion: 'Calle Alfonso Ugarte Nro. 1338, Chiclayo',
        celular: '+51 979 657 330',
      );

      await ServicioEmpresaSupabase.sincronizarLocal(perfil);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('biz_nombre'), equals('Exclusividades Jean Claudio'));
      expect(prefs.getString('biz_ruc'), equals('20539028121'));
      expect(prefs.getString('biz_dir'), contains('Alfonso Ugarte'));
      expect(prefs.getString('biz_tel'), equals('+51 979 657 330'));
    });
  });
}
