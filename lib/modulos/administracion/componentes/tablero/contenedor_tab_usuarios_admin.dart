import 'package:bipenc/servicios/supabase/servicio_usuarios.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';

import '../tab_usuarios.dart';

/// Contenedor que conecta [TabUsuarios] con las operaciones de Supabase y feedback UI.
class ContenedorTabUsuariosAdmin extends StatelessWidget {
  /// Crea el contenedor de la pestaña de usuarios.
  const ContenedorTabUsuariosAdmin({required this.usuarios, super.key});

  /// Lista reactiva de perfiles globales.
  final List<Map<String, dynamic>> usuarios;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TabUsuarios(
      usuarios: usuarios,
      onUpdate: (id, field, value) => _actualizarCampo(context, id, field, value),
      onEdit: (id, data) => _editarPerfil(context, id, data),
      onInvite: (email, nombre, apellido, rol, {dni, password}) =>
          _ejecutarConFeedback(
        context,
        cs,
        accion: () => ServicioUsuariosSupabase.invitarUsuario(
          email: email,
          nombre: nombre,
          apellido: apellido,
          rol: rol,
          dni: dni,
          password: password,
        ),
        mensajeExito: 'Usuario creado correctamente',
      ),
      onEstado: (id, estado) => _ejecutarConFeedback(
        context,
        cs,
        accion: () => ServicioUsuariosSupabase.actualizarEstado(id, estado),
        mensajeExito: 'Estado actualizado a $estado',
      ),
      onDelete: (id) => _ejecutarConFeedback(
        context,
        cs,
        accion: () => ServicioUsuariosSupabase.eliminarUsuario(id),
        mensajeExito: 'Usuario eliminado',
      ),
      onResetPassword: (id, nuevaClave) => _ejecutarConFeedback(
        context,
        cs,
        accion: () =>
            ServicioUsuariosSupabase.restablecerPassword(id, nuevaClave),
        mensajeExito: 'Contraseña actualizada',
      ),
    );
  }

  Future<void> _actualizarCampo(
    BuildContext context,
    String id,
    String field,
    dynamic value,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    await ServicioUsuariosSupabase.actualizarCampoPerfil(id, field, value);
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Actualizado: $field a $value')),
    );
  }

  Future<void> _editarPerfil(
    BuildContext context,
    String id,
    Map<String, dynamic> data,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    await ServicioUsuariosSupabase.actualizarDatosPerfil(id, data);
    if (!context.mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Usuario actualizado')),
    );
  }

  Future<void> _ejecutarConFeedback(
    BuildContext context,
    ColorScheme cs, {
    required Future<void> Function() accion,
    required String mensajeExito,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await accion();
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(mensajeExito)));
    } catch (e, st) {
      RegistroApp.error(
        'Error ejecutando acción sobre usuarios',
        tag: 'ADMIN',
        error: e,
        stackTrace: st,
      );
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: cs.error),
      );
    }
  }
}
