import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

import 'tablero/dialogos_usuarios_admin.dart';

/// Pestaña administrativa de gestión completa (CRUD) de usuarios y roles.
class TabUsuarios extends StatefulWidget {
  final List<Map<String, dynamic>> usuarios;
  final Future<void> Function(String id, String field, String value) onUpdate;
  final Future<void> Function(String id, Map<String, dynamic> data) onEdit;
  final Future<void> Function(
    String email,
    String nombre,
    String apellido,
    String rol, {
    String? dni,
    String? alias,
    String? password,
    bool puedeAnular,
  }) onInvite;
  final Future<void> Function(String id, String estado) onEstado;
  final Future<void> Function(String id)? onDelete;
  final Future<void> Function(
    String id,
    String nuevaClave, {
    bool forzarCambio,
  })? onResetPassword;

  /// Crea la pestaña CRUD de usuarios.
  const TabUsuarios({
    super.key,
    required this.usuarios,
    required this.onUpdate,
    required this.onEdit,
    required this.onInvite,
    required this.onEstado,
    this.onDelete,
    this.onResetPassword,
  });

  @override
  State<TabUsuarios> createState() => _TabUsuariosState();
}

class _TabUsuariosState extends State<TabUsuarios> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _filtroRol = 'TODOS';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _filtrarUsuarios() {
    final query = _searchCtrl.text.trim().toLowerCase();
    return widget.usuarios.where((u) {
      final rol = (u['rol'] ?? 'VENTAS').toString().toUpperCase();
      if (_filtroRol != 'TODOS' && rol != _filtroRol) return false;
      if (query.isEmpty) return true;
      final nombre = (u['nombre'] ?? '').toString().toLowerCase();
      final apellido = (u['apellido'] ?? '').toString().toLowerCase();
      final alias = (u['alias'] ?? '').toString().toLowerCase();
      final dni = (u['dni'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();
      return nombre.contains(query) ||
          apellido.contains(query) ||
          alias.contains(query) ||
          dni.contains(query) ||
          email.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtrados = _filtrarUsuarios();

    return Column(
      children: [
        _buildBarraBusqueda(context, cs),
        _buildChipsRol(),
        Expanded(
          child: filtrados.isEmpty
              ? Center(
                  child: Text(
                    'Sin usuarios coincidentes',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  itemCount: filtrados.length,
                  itemBuilder: (context, i) =>
                      _buildTarjetaUsuario(context, cs, isDark, filtrados[i]),
                ),
        ),
      ],
    );
  }

  Widget _buildBarraBusqueda(BuildContext context, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: TextStyle(color: cs.onSurface),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, alias, DNI o correo',
                hintStyle: TextStyle(color: cs.onSurfaceVariant),
                prefixIcon: Icon(Icons.search, color: cs.onSurfaceVariant),
                filled: true,
                fillColor: cs.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: cs.outline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: cs.outline),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => _abrirCrear(context),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Nuevo'),
          ),
        ],
      ),
    );
  }

  Widget _buildChipsRol() {
    const roles = ['TODOS', 'ADMIN', 'ALMACEN', 'VENTAS'];
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: roles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final r = roles[i];
          return ChoiceChip(
            label: Text(r, style: const TextStyle(fontSize: 12)),
            selected: _filtroRol == r,
            onSelected: (_) => setState(() => _filtroRol = r),
          );
        },
      ),
    );
  }

  Widget _buildTarjetaUsuario(
    BuildContext context,
    ColorScheme cs,
    bool isDark,
    Map<String, dynamic> u,
  ) {
    final id = (u['id'] ?? '').toString();
    final nombre = (u['nombre'] ?? '').toString();
    final apellido = (u['apellido'] ?? '').toString();
    final alias = (u['alias'] ?? '').toString();
    final dni = (u['dni'] ?? '').toString();
    final email = (u['email'] ?? '').toString();
    final rawRol = (u['rol'] ?? 'VENTAS').toString().toUpperCase();
    final rol = const {'ADMIN', 'ALMACEN', 'VENTAS'}.contains(rawRol)
        ? rawRol
        : 'VENTAS';
    final estado = (u['estado'] ?? 'ACTIVO').toString().toUpperCase();
    final activo = estado == 'ACTIVO';
    final puedeAnular = u['puede_anular'] == true;
    final reqCambio = u['requiere_cambio_password'] == true;

    return Card(
      color: cs.surface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline),
      ),
      child: ListTile(
        onTap: () => _abrirEditar(context, u),
        title: Text(
          '$nombre $apellido'.trim(),
          style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Alias: $alias${dni.isNotEmpty ? ' · DNI: $dni' : ''}',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
              if (email.isNotEmpty)
                Text(
                  email,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5),
                ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _badge(
                    activo ? 'ACTIVO' : 'INACTIVO',
                    activo
                        ? TokensColor.exitoPara(isDark)
                        : TokensColor.advertenciaPara(isDark),
                  ),
                  if (puedeAnular) _badge('ANULA', cs.primary),
                  if (reqCambio)
                    _badge('CLAVE PENDIENTE', TokensColor.advertenciaPara(isDark)),
                ],
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButton<String>(
              value: rol,
              dropdownColor: cs.surface,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN')),
                DropdownMenuItem(value: 'ALMACEN', child: Text('ALMACEN')),
                DropdownMenuItem(value: 'VENTAS', child: Text('VENTAS')),
              ],
              onChanged: (value) async {
                if (value == null || value == rol) return;
                await widget.onUpdate(id, 'rol', value);
              },
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: cs.onSurfaceVariant),
              color: cs.surface,
              onSelected: (value) => _manejarAccionMenu(context, value, u),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'EDITAR',
                  child: Text('Editar datos completos'),
                ),
                PopupMenuItem(
                  value: activo ? 'INACTIVO' : 'ACTIVO',
                  child: Text(
                    activo ? 'Suspender (INACTIVO)' : 'Reactivar (ACTIVO)',
                    style: TextStyle(
                      color: activo
                          ? TokensColor.advertenciaPara(isDark)
                          : TokensColor.exitoPara(isDark),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: 'RESET_PASS',
                  child: Text(
                    'Cambiar contraseña',
                    style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600),
                  ),
                ),
                PopupMenuItem(
                  value: 'ELIMINAR',
                  child: Text(
                    'Eliminar',
                    style: TextStyle(color: cs.error, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Future<void> _abrirCrear(BuildContext context) async {
    final datos = await DialogosUsuariosAdmin.mostrarCrear(context);
    if (datos == null) return;
    await widget.onInvite(
      datos.email,
      datos.nombre,
      datos.apellido,
      datos.rol,
      dni: datos.dni,
      alias: datos.alias,
      password: datos.password,
      puedeAnular: datos.puedeAnular,
    );
  }

  Future<void> _abrirEditar(BuildContext context, Map<String, dynamic> u) async {
    final id = (u['id'] ?? '').toString();
    final cambios = await DialogosUsuariosAdmin.mostrarEditar(context, u);
    if (cambios == null) return;
    await widget.onEdit(id, cambios);
  }

  Future<void> _manejarAccionMenu(
    BuildContext context,
    String accion,
    Map<String, dynamic> u,
  ) async {
    final id = (u['id'] ?? '').toString();
    final nombre = '${u['nombre'] ?? ''} ${u['apellido'] ?? ''}'.trim();
    if (accion == 'EDITAR') {
      await _abrirEditar(context, u);
      return;
    }
    if (accion == 'RESET_PASS') {
      final res = await DialogosUsuariosAdmin.mostrarResetPassword(
        context,
        nombreCompleto: nombre,
        dni: (u['dni'] ?? '').toString(),
      );
      if (res != null) {
        await widget.onResetPassword?.call(
          id,
          res.password,
          forzarCambio: res.forzarCambio,
        );
      }
      return;
    }
    if (accion == 'ELIMINAR') {
      final ok = await DialogosUsuariosAdmin.confirmarEliminar(context, nombre);
      if (ok) await widget.onDelete?.call(id);
      return;
    }
    await widget.onEstado(id, accion);
  }
}
