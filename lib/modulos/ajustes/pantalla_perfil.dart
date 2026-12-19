import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:bipenc/base/tema_controller.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

class PantallaPerfil extends StatefulWidget {
  const PantallaPerfil({super.key});

  @override
  State<PantallaPerfil> createState() => _PantallaPerfilState();
}

class _PantallaPerfilState extends State<PantallaPerfil> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _apellidoCtrl = TextEditingController();
  final _aliasCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _avatarCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _pass2Ctrl = TextEditingController();
  DateTime? _fechaNacimiento;
  bool _esOnboarding = false;

  bool _loading = true;
  bool _savingProfile = false;
  bool _savingPass = false;
  bool _savingEmail = false;
  String? _appVersion;

  String get _email => ServicioBackend.emailUsuarioActual;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      _appVersion = '${packageInfo.version}+${packageInfo.buildNumber}';
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo cargar la versión en Mi Cuenta',
        tag: 'PERFIL',
        error: e,
        stackTrace: st,
      );
      _appVersion = null;
    }
    final perfil = await ServicioSesion().obtenerPerfil(forceRefresh: true);
    if (!mounted) return;
    final rawAlias = (perfil?.alias ?? '').trim();
    _esOnboarding = rawAlias.isEmpty ||
        rawAlias.toUpperCase() == 'INVITADO' ||
        !(perfil?.perfilCompletado ?? false);
    _nombreCtrl.text =
        (perfil?.nombre == 'Usuario') ? '' : (perfil?.nombre ?? '');
    _apellidoCtrl.text =
        (perfil?.apellido == 'BiPenc') ? '' : (perfil?.apellido ?? '');
    _aliasCtrl.text =
        rawAlias.toUpperCase() == 'INVITADO' ? '' : rawAlias;
    _telefonoCtrl.text = perfil?.telefono ?? '';
    _avatarCtrl.text = perfil?.avatarUrl ?? '';
    _fechaNacimiento = perfil?.fechaNacimiento;
    _emailCtrl.text = _email;
    setState(() => _loading = false);
  }

  Future<void> _seleccionarFechaNacimiento() async {
    final ahora = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaNacimiento ?? DateTime(ahora.year - 25, 1, 1),
      firstDate: DateTime(1930),
      lastDate: DateTime(ahora.year - 14, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _fechaNacimiento = picked);
    }
  }

  String _formatFecha(DateTime? d) {
    if (d == null) return 'Seleccionar fecha de nacimiento *';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  Future<void> _guardarPerfil() async {
    if (!_formKey.currentState!.validate()) return;
    if (_fechaNacimiento == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona tu fecha de nacimiento para continuar'),
          backgroundColor: TokensColor.advertencia,
        ),
      );
      return;
    }
    setState(() => _savingProfile = true);
    final ok = await ServicioBackend.actualizarPerfil(
      nombre: _nombreCtrl.text,
      apellido: _apellidoCtrl.text,
      alias: _aliasCtrl.text,
      avatarUrl: _avatarCtrl.text,
      fechaNacimiento: _fechaNacimiento,
      telefono: _telefonoCtrl.text,
      perfilCompletado: true,
    );
    await ServicioSesion().obtenerPerfil(forceRefresh: true);
    if (!mounted) return;
    setState(() => _savingProfile = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text(ok ? 'Perfil actualizado' : 'No se pudo actualizar perfil'),
        backgroundColor: ok ? TokensColor.exito : TokensColor.error,
      ),
    );
    if (ok && _esOnboarding) {
      context.go('/');
    }
  }

  Future<void> _cambiarPassword() async {
    final p1 = _passCtrl.text.trim();
    final p2 = _pass2Ctrl.text.trim();
    if (p1.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('La contraseña debe tener al menos 8 caracteres')),
      );
      return;
    }
    if (p1 != p2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Las contraseñas no coinciden')),
      );
      return;
    }
    setState(() => _savingPass = true);
    final err = await ServicioBackend.cambiarPassword(nuevaPassword: p1);
    if (!mounted) return;
    setState(() => _savingPass = false);
    if (err == null) {
      _passCtrl.clear();
      _pass2Ctrl.clear();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Contraseña actualizada'),
        backgroundColor: err == null ? TokensColor.exito : TokensColor.error,
      ),
    );
  }

  Future<void> _guardarEmail() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    if (email.isEmpty || !email.endsWith('@bipenc.com')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El correo debe terminar en @bipenc.com')),
      );
      return;
    }
    setState(() => _savingEmail = true);
    final err = await ServicioBackend.cambiarEmail(nuevoEmail: email);
    if (!mounted) return;
    setState(() => _savingEmail = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text(err ?? 'Correo actualizado. Revisa confirmación en tu email.'),
        backgroundColor: err == null ? TokensColor.exito : TokensColor.error,
      ),
    );
  }

  Future<void> _seleccionarFoto() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (photo == null) return;
    final url = await ServicioBackend.subirAvatarPerfil(File(photo.path));
    if (!mounted) return;
    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No se pudo subir la foto'),
            backgroundColor: TokensColor.error),
      );
      return;
    }
    setState(() => _avatarCtrl.text = url);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Foto de perfil cargada'),
          backgroundColor: TokensColor.exito),
    );
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _aliasCtrl.dispose();
    _telefonoCtrl.dispose();
    _emailCtrl.dispose();
    _avatarCtrl.dispose();
    _passCtrl.dispose();
    _pass2Ctrl.dispose();
    super.dispose();
  }

  Widget _tarjetaApariencia(BuildContext context) {
    final temaCtrl = context.watch<TemaController>();
    final esquema = Theme.of(context).colorScheme;
    return Card(
      color: esquema.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: esquema.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('Apariencia',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: esquema.onSurface)),
          ),
          SwitchListTile(
            secondary: Icon(
              temaCtrl.isDarkMode ? Icons.dark_mode : Icons.light_mode,
              color: esquema.primary,
            ),
            title: const Text('Modo Oscuro'),
            subtitle: Text(
              temaCtrl.isDarkMode
                  ? 'Tema oscuro corporativo activo'
                  : 'Tema claro corporativo activo',
              style: TextStyle(color: esquema.onSurfaceVariant),
            ),
            value: temaCtrl.isDarkMode,
            onChanged: (val) {
              RegistroApp.info(
                'Switch Modo Oscuro / Claro: ${val ? 'Oscuro' : 'Claro'}',
                tag: 'UX_ACCION',
              );
              temaCtrl.setDarkMode(val);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    if (_loading) {
      return Scaffold(
        backgroundColor: tema.scaffoldBackgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: AppBar(
          title: const Text('Mi Cuenta'),
          backgroundColor: esquema.surface),
      body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _tarjetaApariencia(context),
            const SizedBox(height: 16),
            if (_appVersion != null)
              Card(
                color: esquema.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: esquema.outline),
                ),
                child: ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('Versión de BiPenc'),
                  subtitle: Text(_appVersion!),
                  trailing: const Text('INSTALADA'),
                ),
              ),
            if (_appVersion != null) const SizedBox(height: 16),
            Card(
              color: esquema.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: esquema.outline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Datos de perfil',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Correo',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonalIcon(
                          onPressed: _savingEmail ? null : _guardarEmail,
                          icon: const Icon(Icons.alternate_email),
                          label: Text(_savingEmail
                              ? 'Guardando...'
                              : 'Actualizar Correo'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _nombreCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nombre',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Requerido'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _apellidoCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Apellido *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Requerido'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _aliasCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Alias (aparece en boletas) *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final val = (v ?? '').trim();
                          if (val.isEmpty || val.toUpperCase() == 'INVITADO') {
                            return 'Ingresa un alias personal válido';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _telefonoCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono / Celular *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().length < 7)
                            ? 'Ingresa un teléfono válido'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _seleccionarFechaNacimiento,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Fecha de nacimiento *',
                            border: OutlineInputBorder(),
                            suffixIcon: Icon(Icons.calendar_today),
                          ),
                          child: Text(
                            _formatFecha(_fechaNacimiento),
                            style: TextStyle(
                              color: _fechaNacimiento == null
                                  ? esquema.onSurfaceVariant
                                  : esquema.onSurface,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _avatarCtrl,
                        decoration: const InputDecoration(
                          labelText: 'URL de foto de perfil (opcional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: _seleccionarFoto,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Subir foto'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _savingProfile ? null : _guardarPerfil,
                        icon: _savingProfile
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.save),
                        label: const Text('Guardar Perfil'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: esquema.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: esquema.outline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Cambiar contraseña',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Nueva contraseña',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _pass2Ctrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirmar nueva contraseña',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _savingPass ? null : _cambiarPassword,
                      icon: _savingPass
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.lock_reset),
                      label: const Text('Actualizar Contraseña'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
    );
  }
}
