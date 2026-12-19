import 'package:flutter/material.dart';
import 'package:bipenc/servicios/supabase/servicio_usuarios.dart';

/// Datos capturados al crear o invitar un usuario desde Administración.
typedef DatosCreacionUsuario = ({
  String email,
  String nombre,
  String apellido,
  String rol,
  String dni,
  String alias,
  String password,
  bool puedeAnular,
});

/// Diálogos modales seguros para el CRUD completo de usuarios administrativos.
abstract final class DialogosUsuariosAdmin {
  /// Muestra el formulario modal para crear un usuario nuevo con búsqueda por DNI.
  static Future<DatosCreacionUsuario?> mostrarCrear(BuildContext context) {
    return showDialog<DatosCreacionUsuario>(
      context: context,
      builder: (_) => const _DialogoCrearUsuario(),
    );
  }

  /// Muestra el formulario modal para editar todos los datos de [usuario].
  static Future<Map<String, dynamic>?> mostrarEditar(
    BuildContext context,
    Map<String, dynamic> usuario,
  ) {
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _DialogoEditarUsuario(usuario: usuario),
    );
  }

  /// Muestra el diálogo para restablecer contraseña (con atajos DNI / 123456).
  static Future<({String password, bool forzarCambio})?> mostrarResetPassword(
    BuildContext context, {
    required String nombreCompleto,
    String dni = '',
  }) {
    return showDialog<({String password, bool forzarCambio})>(
      context: context,
      builder: (_) => _DialogoResetPassword(
        nombreCompleto: nombreCompleto,
        dni: dni,
      ),
    );
  }

  /// Solicita confirmación antes de eliminar permanentemente un usuario.
  static Future<bool> confirmarEliminar(
    BuildContext context,
    String nombreCompleto,
  ) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          title: Text('Eliminar usuario', style: TextStyle(color: cs.onSurface)),
          content: Text(
            '¿Eliminar permanentemente a $nombreCompleto de acceso y perfiles? '
            'Esta acción no se puede deshacer.',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: cs.error,
                foregroundColor: cs.onError,
                minimumSize: const Size(48, 48),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );
    return res == true;
  }
}

class _DialogoCrearUsuario extends StatefulWidget {
  const _DialogoCrearUsuario();

  @override
  State<_DialogoCrearUsuario> createState() => _DialogoCrearUsuarioState();
}

class _DialogoCrearUsuarioState extends State<_DialogoCrearUsuario> {
  final _dniCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _apellidoCtrl = TextEditingController();
  final _aliasCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String _rol = 'VENTAS';
  bool _puedeAnular = false;
  bool _buscandoDni = false;

  @override
  void dispose() {
    _dniCtrl.dispose();
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _aliasCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _buscarDni() async {
    final dni = _dniCtrl.text.trim();
    if (dni.length != 8) return;
    setState(() => _buscandoDni = true);
    final res = await ServicioUsuariosSupabase.consultarDni(dni);
    if (!mounted) return;
    setState(() => _buscandoDni = false);

    final full = (res?['nombre_razon_social'] ?? '').toString().trim();
    if (full.isEmpty) return;
    final parts = full.split(RegExp(r'\s+'));
    if (parts.length >= 3) {
      _apellidoCtrl.text = '${parts[0]} ${parts[1]}';
      _nombreCtrl.text = parts.sublist(2).join(' ');
      if (_aliasCtrl.text.trim().isEmpty) {
        _aliasCtrl.text = parts[2].toUpperCase();
      }
      _emailCtrl.text =
          '${_nombreCtrl.text[0]}${parts[0]}${parts[1][0]}@exclusividadesjeanclaudio.online'
              .toLowerCase();
    } else {
      _nombreCtrl.text = full;
      if (_aliasCtrl.text.trim().isEmpty) {
        _aliasCtrl.text = parts.first.toUpperCase();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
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
                  child: _campoTexto(
                    cs,
                    _dniCtrl,
                    'DNI (8 dígitos)',
                    keyboard: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Buscar DNI',
                  onPressed: _buscandoDni ? null : _buscarDni,
                  icon: _buscandoDni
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
            _campoTexto(cs, _nombreCtrl, 'Nombre(s)'),
            const SizedBox(height: 8),
            _campoTexto(cs, _apellidoCtrl, 'Apellidos'),
            const SizedBox(height: 8),
            _campoTexto(cs, _aliasCtrl, 'Alias (opcional, ej. ARIANA)'),
            const SizedBox(height: 8),
            _campoTexto(
              cs,
              _emailCtrl,
              'Email corporativo',
              keyboard: TextInputType.emailAddress,
            ),
            const SizedBox(height: 8),
            _campoTexto(cs, _passCtrl, 'Clave inicial (si vacío = DNI)'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _rol,
              dropdownColor: cs.surface,
              items: const [
                DropdownMenuItem(value: 'VENTAS', child: Text('VENTAS')),
                DropdownMenuItem(value: 'ALMACEN', child: Text('ALMACEN')),
                DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN')),
              ],
              onChanged: (v) => setState(() => _rol = v ?? 'VENTAS'),
              decoration: _decoracionInput(cs, 'Rol'),
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Permitir anular ventas'),
              value: _puedeAnular,
              onChanged: (v) => setState(() => _puedeAnular = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.pop<DatosCreacionUsuario>(context, (
            email: _emailCtrl.text.trim(),
            nombre: _nombreCtrl.text.trim(),
            apellido: _apellidoCtrl.text.trim(),
            rol: _rol,
            dni: _dniCtrl.text.trim(),
            alias: _aliasCtrl.text.trim().toUpperCase(),
            password: _passCtrl.text.trim(),
            puedeAnular: _puedeAnular,
          )),
          child: const Text('Crear'),
        ),
      ],
    );
  }
}

class _DialogoEditarUsuario extends StatefulWidget {
  final Map<String, dynamic> usuario;
  const _DialogoEditarUsuario({required this.usuario});

  @override
  State<_DialogoEditarUsuario> createState() => _DialogoEditarUsuarioState();
}

class _DialogoEditarUsuarioState extends State<_DialogoEditarUsuario> {
  late final TextEditingController _emailCtrl;
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _apellidoCtrl;
  late final TextEditingController _aliasCtrl;
  late final TextEditingController _dniCtrl;
  late String _rol;
  late String _estado;
  late bool _puedeAnular;
  late bool _requiereCambio;

  @override
  void initState() {
    super.initState();
    final u = widget.usuario;
    _emailCtrl = TextEditingController(text: (u['email'] ?? '').toString());
    _nombreCtrl = TextEditingController(text: (u['nombre'] ?? '').toString());
    _apellidoCtrl =
        TextEditingController(text: (u['apellido'] ?? '').toString());
    _aliasCtrl = TextEditingController(text: (u['alias'] ?? '').toString());
    _dniCtrl = TextEditingController(text: (u['dni'] ?? '').toString());
    final rawRol = (u['rol'] ?? 'VENTAS').toString().toUpperCase();
    _rol = const {'ADMIN', 'ALMACEN', 'VENTAS'}.contains(rawRol)
        ? rawRol
        : 'VENTAS';
    final rawEstado = (u['estado'] ?? 'ACTIVO').toString().toUpperCase();
    _estado = rawEstado == 'INACTIVO' ? 'INACTIVO' : 'ACTIVO';
    _puedeAnular = u['puede_anular'] == true;
    _requiereCambio = u['requiere_cambio_password'] == true;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _aliasCtrl.dispose();
    _dniCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Text('Editar usuario', style: TextStyle(color: cs.onSurface)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _campoTexto(cs, _nombreCtrl, 'Nombre(s)'),
            const SizedBox(height: 8),
            _campoTexto(cs, _apellidoCtrl, 'Apellidos'),
            const SizedBox(height: 8),
            _campoTexto(cs, _aliasCtrl, 'Alias'),
            const SizedBox(height: 8),
            _campoTexto(
              cs,
              _dniCtrl,
              'DNI',
              keyboard: TextInputType.number,
            ),
            const SizedBox(height: 8),
            _campoTexto(
              cs,
              _emailCtrl,
              'Email corporativo',
              keyboard: TextInputType.emailAddress,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _rol,
              dropdownColor: cs.surface,
              items: const [
                DropdownMenuItem(value: 'VENTAS', child: Text('VENTAS')),
                DropdownMenuItem(value: 'ALMACEN', child: Text('ALMACEN')),
                DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN')),
              ],
              onChanged: (v) => setState(() => _rol = v ?? _rol),
              decoration: _decoracionInput(cs, 'Rol'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _estado,
              dropdownColor: cs.surface,
              items: const [
                DropdownMenuItem(value: 'ACTIVO', child: Text('ACTIVO')),
                DropdownMenuItem(value: 'INACTIVO', child: Text('INACTIVO')),
              ],
              onChanged: (v) => setState(() => _estado = v ?? _estado),
              decoration: _decoracionInput(cs, 'Estado'),
            ),
            const SizedBox(height: 4),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Permitir anular ventas'),
              value: _puedeAnular,
              onChanged: (v) => setState(() => _puedeAnular = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Forzar cambio de clave al entrar'),
              value: _requiereCambio,
              onChanged: (v) => setState(() => _requiereCambio = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () {
            final email = _emailCtrl.text.trim().toLowerCase();
            Navigator.pop<Map<String, dynamic>>(context, {
              if (email.isNotEmpty) 'email': email,
              'nombre': _nombreCtrl.text.trim(),
              'apellido': _apellidoCtrl.text.trim(),
              'alias': _aliasCtrl.text.trim().toUpperCase(),
              'dni': _dniCtrl.text.trim(),
              'rol': _rol,
              'estado': _estado,
              'puede_anular': _puedeAnular,
              'requiere_cambio_password': _requiereCambio,
            });
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _DialogoResetPassword extends StatefulWidget {
  final String nombreCompleto;
  final String dni;
  const _DialogoResetPassword({required this.nombreCompleto, required this.dni});

  @override
  State<_DialogoResetPassword> createState() => _DialogoResetPasswordState();
}

class _DialogoResetPasswordState extends State<_DialogoResetPassword> {
  final _passCtrl = TextEditingController();
  bool _forzarCambio = true;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dniLimpio = widget.dni.trim();
    return AlertDialog(
      backgroundColor: cs.surface,
      title: Text(
        'Nueva clave: ${widget.nombreCompleto}',
        style: TextStyle(color: cs.onSurface, fontSize: 15),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _campoTexto(cs, _passCtrl, 'Nueva contraseña (mín. 6 caracteres)'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (dniLimpio.length >= 6)
                ActionChip(
                  label: Text('Usar DNI ($dniLimpio)'),
                  onPressed: () => setState(() => _passCtrl.text = dniLimpio),
                ),
              ActionChip(
                label: const Text('Usar 123456'),
                onPressed: () => setState(() => _passCtrl.text = '123456'),
              ),
            ],
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Pedir cambio al iniciar sesión'),
            value: _forzarCambio,
            onChanged: (v) => setState(() => _forzarCambio = v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () {
            final pass = _passCtrl.text.trim();
            if (pass.length < 6) return;
            Navigator.pop(context, (password: pass, forzarCambio: _forzarCambio));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

InputDecoration _decoracionInput(ColorScheme cs, String label) {
  return InputDecoration(
    labelText: label,
    hintText: label,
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
  );
}

Widget _campoTexto(
  ColorScheme cs,
  TextEditingController ctrl,
  String hint, {
  TextInputType keyboard = TextInputType.text,
}) {
  return TextField(
    controller: ctrl,
    keyboardType: keyboard,
    style: TextStyle(color: cs.onSurface),
    decoration: _decoracionInput(cs, hint),
  );
}
