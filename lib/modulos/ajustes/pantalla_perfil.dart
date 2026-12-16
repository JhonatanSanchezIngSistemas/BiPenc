import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/servicios/servicio_backend.dart';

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

  String get _email => Supabase.instance.client.auth.currentUser?.email ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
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
          backgroundColor: Colors.orange,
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
        backgroundColor: ok ? Colors.green : Colors.redAccent,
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
        backgroundColor: err == null ? Colors.green : Colors.redAccent,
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
        backgroundColor: err == null ? Colors.green : Colors.redAccent,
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
            backgroundColor: Colors.redAccent),
      );
      return;
    }
    setState(() => _avatarCtrl.text = url);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Foto de perfil cargada'),
          backgroundColor: Colors.teal),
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0E1422), Color(0xFF101827), Color(0xFF0F0F1A)],
            ),
          ),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
          title: const Text('Mi Cuenta'),
          backgroundColor: const Color(0xFF121B2B)),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0E1422), Color(0xFF101827), Color(0xFF0F0F1A)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: const Color(0xFF121B2B),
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
                                  ? Colors.white54
                                  : Colors.white,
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
              color: const Color(0xFF121B2B),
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
      ),
    );
  }
}
