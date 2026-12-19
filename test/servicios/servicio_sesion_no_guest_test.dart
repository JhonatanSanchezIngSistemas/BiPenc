import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:flutter_test/flutter_test.dart';

class _SinSesionBackend extends ProveedorBackend {
  @override
  Future<SesionBackend?> obtenerSesionActual() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  tearDown(() {
    ServicioBackend.usarProveedor(ProveedorSupabase());
    ServicioSesion().limpiarSesion();
  });

  test('obtenerPerfil sin sesión activa retorna null y nunca crea INVITADO',
      () async {
    ServicioBackend.usarProveedor(_SinSesionBackend());
    ServicioSesion().limpiarSesion();

    final perfil = await ServicioSesion().obtenerPerfil(forceRefresh: true);
    expect(perfil, isNull);
    expect(ServicioSesion().perfil, isNull);
  });
}
