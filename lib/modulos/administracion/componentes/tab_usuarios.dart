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
                  style: const TextStyle(color: TokensColor.textoPrimario),
                  decoration: InputDecoration(
                    hintText: 'Buscar usuario (nombre, alias)',
                    hintStyle: const TextStyle(color: TokensColor.textoMuted),
                    prefixIcon: const Icon(Icons.search, color: TokensColor.textoSecundario),
                    filled: true,
                    fillColor: TokensColor.superficie,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: TokensColor.borde),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: TokensColor.borde),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: () => _invitarUsuarioDialog(context),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Invitar'),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtrados.isEmpty
              ? const Center(
                  child: Text('Sin usuarios coincidentes',
                      style: TextStyle(color: TokensColor.textoSecundario)))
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
                      color: TokensColor.superficie,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: TokensColor.borde),
                      ),
                      child: ListTile(
                        title: Text('$nombre $apellido',
                            style: const TextStyle(
                                color: TokensColor.textoPrimario, fontWeight: FontWeight.bold)),
                        subtitle: Text('Alias: $alias • Estado: $estado',
                            style: const TextStyle(color: TokensColor.textoSecundario, fontSize: 12)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButton<String>(
                              value: const {'ADMIN', 'ALMACEN', 'VENTAS'}.contains(rol)
                                  ? rol
                                  : 'VENTAS',
                              dropdownColor: TokensColor.superficie,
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
                              icon: const Icon(Icons.more_vert, color: TokensColor.textoSecundario),
                              color: TokensColor.superficie,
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
                                const PopupMenuItem(
                                  value: 'RESET_PASS',
                                  child: Text('CAMBIAR CLAVE', style: TextStyle(color: TokensColor.primario, fontWeight: FontWeight.w600)),
                                ),
                                const PopupMenuItem(
                                  value: 'ELIMINAR',
                                  child: Text('ELIMINAR', style: TextStyle(color: TokensColor.error, fontWeight: FontWeight.w600)),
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
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: TokensColor.superficie,
          title: const Text('Crear usuario', style: TextStyle(color: TokensColor.textoPrimario)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _simpleField(dniCtrl, 'DNI (8 dígitos)'),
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
                _simpleField(nombreCtrl, 'Nombre(s)'),
                const SizedBox(height: 8),
                _simpleField(apellidoCtrl, 'Apellidos'),
                const SizedBox(height: 8),
                _simpleField(emailCtrl, 'Email corporativo'),
                const SizedBox(height: 8),
                _simpleField(passCtrl, 'Clave inicial (si vacío = DNI)'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: rol,
                  dropdownColor: TokensColor.superficie,
                  items: const [
                    DropdownMenuItem(value: 'VENTAS', child: Text('VENTAS')),
                    DropdownMenuItem(value: 'ALMACEN', child: Text('ALMACEN')),
                    DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN')),
                  ],
                  onChanged: (value) => rol = value ?? 'VENTAS',
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: TokensColor.superficieElevada,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: TokensColor.borde),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: TokensColor.borde),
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
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Crear')),
          ],
        ),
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
      builder: (ctx) => AlertDialog(
        backgroundColor: TokensColor.superficie,
        title: Text('Nueva clave: $nombreCompleto',
            style: const TextStyle(color: TokensColor.textoPrimario, fontSize: 15)),
        content: _simpleField(passCtrl, 'Nueva contraseña (mín. 6 caracteres)'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar')),
        ],
      ),
    );
    if (ok == true && passCtrl.text.trim().length >= 6) {
      await widget.onResetPassword?.call(id, passCtrl.text.trim());
    }
  }

  Future<void> _confirmarEliminarDialog(
      BuildContext context, String id, String nombreCompleto) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TokensColor.superficie,
        title: const Text('Eliminar usuario', style: TextStyle(color: TokensColor.textoPrimario)),
        content: Text('¿Eliminar permanentemente a $nombreCompleto?',
            style: const TextStyle(color: TokensColor.textoSecundario)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: TokensColor.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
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
      builder: (ctx) => AlertDialog(
        backgroundColor: TokensColor.superficie,
        title: const Text('Editar usuario', style: TextStyle(color: TokensColor.textoPrimario)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _simpleField(nombreCtrl, 'Nombre'),
            const SizedBox(height: 8),
            _simpleField(apellidoCtrl, 'Apellido'),
            const SizedBox(height: 8),
            _simpleField(aliasCtrl, 'Alias'),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar')),
        ],
      ),
    );

    if (ok == true) {
      await widget.onEdit(id, {
        'nombre': nombreCtrl.text.trim(),
        'apellido': apellidoCtrl.text.trim(),
        'alias': aliasCtrl.text.trim(),
      });
    }
  }

  Widget _simpleField(TextEditingController ctrl, String hint) {
    return TextField(
      controller: ctrl,
      style: const TextStyle(color: TokensColor.textoPrimario),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: TokensColor.textoMuted),
        filled: true,
        fillColor: TokensColor.superficieElevada,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: TokensColor.borde),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: TokensColor.borde),
        ),
      ),
    );
  }
}
