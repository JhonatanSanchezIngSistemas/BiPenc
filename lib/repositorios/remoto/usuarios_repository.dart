import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/perfil.dart';
import 'package:bipenc/repositorios/remoto/usuarios_auth_helper.dart';
import 'package:bipenc/repositorios/remoto/ventas_payload_mapper.dart';
import 'package:bipenc/utilidades/alias.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Contrato remoto para autenticación, perfiles y verificación de PIN admin.
abstract interface class UsuariosRemotoRepository {
  Future<Perfil?> obtenerPerfil();
  Future<bool?> verificarPinAdmin(String pin);
  Future<bool> actualizarPerfil({
    required String nombre,
    required String apellido,
    required String alias,
    String? avatarUrl,
    DateTime? fechaNacimiento,
    String? telefono,
    bool? perfilCompletado,
  });
  Future<String?> cambiarPassword({required String nuevaPassword});
  Future<String?> cambiarEmail({required String nuevoEmail});
  Future<String> obtenerAliasVendedorActual();
  Future<String?> ensurePerfilConAlias();
  Future<Perfil?> crearPerfilDeRecuperacion();
  Future<AuthResponse?> iniciarSesion(String email, String password);
  Future<void> actualizarPasswordObligatoria(String nuevaPassword);
  Future<bool> desbloquearIpLogin(String ip);
}

/// Implementación Supabase de [UsuariosRemotoRepository].
class SupabaseUsuariosRepository implements UsuariosRemotoRepository {
  SupabaseUsuariosRepository({
    SupabaseClient? client,
    SupabaseClient Function()? clientProvider,
    SupabaseClient? Function()? maybeClientProvider,
  })  : _clientProvider =
            clientProvider ??
            (client != null ? () => client : () => Supabase.instance.client),
        _maybeClientProvider =
            maybeClientProvider ??
            (client != null
                ? () => client
                : () {
                    try {
                      return Supabase.instance.client;
                    } catch (e) {
                      RegistroApp.debug(
                        'Cliente Supabase no disponible: $e',
                        tag: 'USUARIOS',
                      );
                      return null;
                    }
                  });

  final SupabaseClient Function() _clientProvider;
  final SupabaseClient? Function() _maybeClientProvider;
  late final UsuariosAuthHelper _auth = UsuariosAuthHelper(
    clientProvider: _clientProvider,
    maybeClientProvider: _maybeClientProvider,
  );

  SupabaseClient get _client => _clientProvider();

  @override
  Future<Perfil?> obtenerPerfil() async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        RegistroApp.warning('currentUser es null', tag: 'PERFIL');
        return null;
      }

      final response = await _client
          .from('perfiles')
          .select(
            'id, nombre, apellido, alias, rol, estado, device_id, foto_url, '
            'dni, fecha_nacimiento, telefono, perfil_completado, puede_anular, '
            'requiere_cambio_password',
          )
          .eq('id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 5));

      if (response == null) {
        RegistroApp.warning(
          'No se encontró fila en perfiles para userId: ${user.id}',
          tag: 'PERFIL',
        );
        return null;
      }

      RegistroApp.debug(
        'Perfil cargado: alias=${response['alias']} rol=${response['rol']}',
        tag: 'PERFIL',
      );
      return Perfil.fromMap(response);
    } catch (e) {
      RegistroApp.error('Error obteniendo perfil', tag: 'PERFIL', error: e);
      return null;
    }
  }

  @override
  Future<bool?> verificarPinAdmin(String pin) => _auth.verificarPinAdmin(pin);

  @override
  Future<bool> actualizarPerfil({
    required String nombre,
    required String apellido,
    required String alias,
    String? avatarUrl,
    DateTime? fechaNacimiento,
    String? telefono,
    bool? perfilCompletado,
  }) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) return false;

      final payload = <String, dynamic>{
        'nombre': nombre.trim(),
        'apellido': apellido.trim(),
        'alias': alias.trim().toUpperCase(),
        if (fechaNacimiento != null)
          'fecha_nacimiento': fechaNacimiento.toIso8601String().split('T').first,
        if (telefono != null && telefono.trim().isNotEmpty)
          'telefono': telefono.trim(),
        if (perfilCompletado != null) 'perfil_completado': perfilCompletado,
        if (avatarUrl != null && avatarUrl.trim().isNotEmpty)
          'foto_url': avatarUrl.trim(),
      };

      try {
        await _client.from('perfiles').update(payload).eq('id', user.id);
      } on PostgrestException catch (e) {
        if (VentasPayloadMapper.isMissingColumnError(e, 'foto_url') &&
            payload.containsKey('foto_url')) {
          payload['avatar_url'] = payload.remove('foto_url');
          await _client.from('perfiles').update(payload).eq('id', user.id);
        } else {
          rethrow;
        }
      }
      return true;
    } catch (e) {
      RegistroApp.error('Error actualizando perfil', tag: 'PERFIL', error: e);
      return false;
    }
  }

  @override
  Future<String?> cambiarPassword({required String nuevaPassword}) =>
      _auth.cambiarPassword(nuevaPassword: nuevaPassword);

  @override
  Future<String?> cambiarEmail({required String nuevoEmail}) =>
      _auth.cambiarEmail(nuevoEmail: nuevoEmail);

  @override
  Future<String> obtenerAliasVendedorActual() async {
    final perfil = await obtenerPerfil();
    if (perfil != null) {
      final base = perfil.nombre.trim().isNotEmpty ? perfil.nombre : perfil.alias;
      if (base.trim().isNotEmpty) return Alias.primerNombre(base);
    }
    final email = _client.auth.currentUser?.email;
    if (email != null && email.contains('@')) {
      return Alias.primerNombre(email.split('@').first, fallback: 'Vendedor');
    }
    return 'Vendedor';
  }

  @override
  Future<String?> ensurePerfilConAlias() async {
    final existing = await obtenerPerfil();
    if (existing != null && existing.alias.isNotEmpty) return existing.alias;

    final recovered = await crearPerfilDeRecuperacion();
    if (recovered != null && recovered.alias.isNotEmpty) return recovered.alias;
    return null;
  }

  @override
  Future<Perfil?> crearPerfilDeRecuperacion() async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) return null;

      final email = user.email ?? 'usuario';
      final base = email.split('@').first;
      final nombre = base.length > 1
          ? base[0].toUpperCase() + base.substring(1)
          : base.toUpperCase();
      const apellido = 'BiPenc';
      final alias = Alias.generarAlias(nombre, apellido);
      const String rol = 'USER';

      RegistroApp.info(
        'Creando perfil de recuperación: alias=$alias rol=$rol',
        tag: 'PERFIL',
      );

      for (var attempt = 0; attempt < 5; attempt++) {
        final suffix = attempt == 0 ? '' : '${attempt + 1}';
        final candidate = '$alias$suffix';
        try {
          await _client.from('perfiles').insert({
            'id': user.id,
            'nombre': nombre,
            'apellido': apellido,
            'alias': candidate,
            'rol': rol,
            'estado': 'ACTIVO',
          });
          return Perfil(
            id: user.id,
            nombre: nombre,
            apellido: apellido,
            alias: candidate,
            rol: rol,
            estado: 'ACTIVO',
          );
        } on PostgrestException catch (e) {
          if (e.code == '23505') {
            RegistroApp.warning(
              'Alias duplicado ($candidate), reintentando con sufijo...',
              tag: 'PERFIL',
            );
            continue;
          }
          rethrow;
        }
      }
      throw Exception('No se pudo generar alias único');
    } catch (e) {
      RegistroApp.error(
        'No se pudo crear perfil de recuperación',
        tag: 'PERFIL',
        error: e,
      );
      return null;
    }
  }

  @override
  Future<AuthResponse?> iniciarSesion(String email, String password) =>
      _auth.iniciarSesion(email, password);

  @override
  Future<void> actualizarPasswordObligatoria(String nuevaPassword) =>
      _auth.actualizarPasswordObligatoria(nuevaPassword);

  @override
  Future<bool> desbloquearIpLogin(String ip) => _auth.desbloquearIpLogin(ip);
}
