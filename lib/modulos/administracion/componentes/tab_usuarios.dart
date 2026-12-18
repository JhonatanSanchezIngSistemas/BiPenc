import 'package:flutter/material.dart';
import '../../../servicios/supabase/servicio_usuarios.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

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
    String? password,
  }) onInvite;
  final Future<void> Function(String id, String estado) onEstado;
  final Future<void> Function(String id)? onDelete;
  final Future<void> Function(String id, String nuevaClave)? onResetPassword;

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

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtrados = widget.usuarios.where((u) {
      if (query.isEmpty) return true;
      final nombre = (u['nombre'] ?? '').toString().toLowerCase();
      final apellido = (u['apellido'] ?? '').toString().toLowerCase();
      final alias = (u['alias'] ?? '').toString().toLowerCase();
      return nombre.contains(query) ||
          apellido.contains(query) ||
          alias.contains(query);
    }).toList();

    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: cs.onSurface),
                  decoration: InputDecoration(
                    hintText: 'Buscar usuario (nombre, alias)',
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
              const SizedBox(width: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _invitarUsuarioDialog(context),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Invitar'),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtrados.isEmpty
              ? Center(
                  child: Text('Sin usuarios coincidentes',
                      style: TextStyle(color: cs.onSurfaceVariant)))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtrados.length,
                  itemBuilder: (context, i) {
                    final u = filtrados[i];
                    final id = (u['id'] ?? '').toString();
                    final nombre = (u['nombre'] ?? '').toString();
                    final apellido = (u['apellido'] ?? '').toString();
                    final alias = (u['alias'] ?? '').toString();
                    final rol = (u['rol'] ?? 'VENTAS').toString().toUpperCase();
                    final estado = (u['estado'] ?? 'ACTIVO').toString().toUpperCase();

                    return Card(
                      color: cs.surface,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: cs.outline),
                      ),
                      child: ListTile(
                        title: Text('$nombre $apellido',
                            style: TextStyle(
                                color: cs.onSurface, fontWeight: FontWeight.bold)),
                        subtitle: Text('Alias: $alias • Estado: $estado',
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButton<String>(
                              value: const {'ADMIN', 'ALMACEN', 'VENTAS'}.contains(rol)
                                  ? rol
                                  : 'VENTAS',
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
                            const SizedBox(width: 6),
                            PopupMenuButton<String>(
                              icon: Icon(Icons.more_vert, color: cs.onSurfaceVariant),
                              color: cs.surface,
                              onSelected: (value) async {
                                if (value == 'RESET_PASS') {
                                  await _resetPasswordDialog(context, id, '$nombre $apellido');
                                  return;
                                }
                                if (value == 'ELIMINAR') {
                                  await _confirmarEliminarDialog(context, id, '$nombre $apellido');
                                  return;
                                }
                                await widget.onEstado(id, value);
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'ACTIVO',
                                  child: Text('ACTIVAR', style: TextStyle(color: TokensColor.exito, fontWeight: FontWeight.w600)),
                                ),
                                const PopupMenuItem(
                                  value: 'INACTIVO',
                                  child: Text('DESACTIVAR', style: TextStyle(color: TokensColor.advertencia, fontWeight: FontWeight.w600)),
                                ),
                                PopupMenuItem(
                                  value: 'RESET_PASS',
                                  child: Text('CAMBIAR CLAVE', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600)),
                                ),
                                PopupMenuItem(
                                  value: 'ELIMINAR',
                                  child: Text('ELIMINAR', style: TextStyle(color: cs.error, fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ),
                          ],
                        ),
                        onTap: () => _editarUsuarioDialog(context, u),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _invitarUsuarioDialog(BuildContext context) async {
    final dniCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final nombreCtrl = TextEditingController();
    final apellidoCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String rol = 'VENTAS';
    bool buscandoDni = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final cs = Theme.of(ctx).colorScheme;
          return AlertDialog(
            backgroundColor: cs.surface,
            title: Text('Crear usuario', style: TextStyle(color: cs.onSurface)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _simpleField(ctx, dniCtrl, 'DNI (8 dígitos)'),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: buscandoDni
                            ? null
                            : () async {
                                final dni = dniCtrl.text.trim();
                                if (dni.length != 8) return;
                                setDialogState(() => buscandoDni = true);
                                final res = await ServicioUsuariosSupabase.consultarDni(dni);
                                if (!ctx.mounted) return;
                                setDialogState(() => buscandoDni = false);
                                final full = (res?['nombre_razon_social'] ?? '').toString().trim();
                                if (full.isNotEmpty) {
                                  final parts = full.split(RegExp(r'\s+'));
                                  if (parts.length >= 3) {
                                    apellidoCtrl.text = '${parts[0]} ${parts[1]}';
                                    nombreCtrl.text = parts.sublist(2).join(' ');
                                    final correo =
                                        '${nombreCtrl.text[0]}${parts[0]}${parts[1][0]}@exclusividadesjeanclaudio.online'
                                            .toLowerCase();
                                    emailCtrl.text = correo;
                                  } else {
                                    nombreCtrl.text = full;
                                  }
                                }
                              },
                        icon: buscandoDni
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.search),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _simpleField(ctx, nombreCtrl, 'Nombre(s)'),
                  const SizedBox(height: 8),
                  _simpleField(ctx, apellidoCtrl, 'Apellidos'),
                  const SizedBox(height: 8),
                  _simpleField(ctx, emailCtrl, 'Email corporativo'),
                  const SizedBox(height: 8),
                  _simpleField(ctx, passCtrl, 'Clave inicial (si vacío = DNI)'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: rol,
                    dropdownColor: cs.surface,
                    items: const [
                      DropdownMenuItem(value: 'VENTAS', child: Text('VENTAS')),
                      DropdownMenuItem(value: 'ALMACEN', child: Text('ALMACEN')),
                      DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN')),
                    ],
                    onChanged: (value) => rol = value ?? 'VENTAS',
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: cs.surfaceContainerHighest,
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
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar')),
              FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Crear')),
            ],
          );
        },
      ),
    );

    if (ok == true) {
      await widget.onInvite(
        emailCtrl.text.trim(),
        nombreCtrl.text.trim(),
        apellidoCtrl.text.trim(),
        rol,
        dni: dniCtrl.text.trim(),
        password: passCtrl.text.trim(),
      );
    }
  }

  Future<void> _resetPasswordDialog(
      BuildContext context, String id, String nombreCompleto) async {
    final passCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          title: Text('Nueva clave: $nombreCompleto',
              style: TextStyle(color: cs.onSurface, fontSize: 15)),
          content: _simpleField(ctx, passCtrl, 'Nueva contraseña (mín. 6 caracteres)'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Guardar')),
          ],
        );
      },
    );
    if (ok == true && passCtrl.text.trim().length >= 6) {
      await widget.onResetPassword?.call(id, passCtrl.text.trim());
    }
  }

  Future<void> _confirmarEliminarDialog(
      BuildContext context, String id, String nombreCompleto) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          title: Text('Eliminar usuario', style: TextStyle(color: cs.onSurface)),
          content: Text('¿Eliminar permanentemente a $nombreCompleto?',
              style: TextStyle(color: cs.onSurfaceVariant)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: cs.error,
                  foregroundColor: cs.onError,
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Eliminar')),
          ],
        );
      },
    );
    if (ok == true) {
      await widget.onDelete?.call(id);
    }
  }

  Future<void> _editarUsuarioDialog(BuildContext context, Map<String, dynamic> u) async {
    final id = (u['id'] ?? '').toString();
    final nombreCtrl = TextEditingController(text: (u['nombre'] ?? '').toString());
    final apellidoCtrl = TextEditingController(text: (u['apellido'] ?? '').toString());
    final aliasCtrl = TextEditingController(text: (u['alias'] ?? '').toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          title: Text('Editar usuario', style: TextStyle(color: cs.onSurface)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _simpleField(ctx, nombreCtrl, 'Nombre'),
              const SizedBox(height: 8),
              _simpleField(ctx, apellidoCtrl, 'Apellido'),
              const SizedBox(height: 8),
              _simpleField(ctx, aliasCtrl, 'Alias'),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Guardar')),
          ],
        );
      },
    );

    if (ok == true) {
      await widget.onEdit(id, {
        'nombre': nombreCtrl.text.trim(),
        'apellido': apellidoCtrl.text.trim(),
        'alias': aliasCtrl.text.trim(),
      });
    }
  }

  Widget _simpleField(BuildContext context, TextEditingController ctrl, String hint) {
    final cs = Theme.of(context).colorScheme;
    return TextField(
      controller: ctrl,
      style: TextStyle(color: cs.onSurface),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: cs.onSurfaceVariant),
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.outline),
        ),
      ),
    );
  }
}
