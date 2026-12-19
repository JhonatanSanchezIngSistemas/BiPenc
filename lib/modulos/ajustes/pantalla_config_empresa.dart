import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_busqueda_documento.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/servicios/supabase/servicio_configuracion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Pantalla unificada de configuración de empresa, perfil fiscal y comprobantes.
///
/// Consolida la identidad corporativa (`BusinessProfile` / `empresa_config`),
/// búsqueda SUNAT por RUC, moneda, tasa de IGV, logo y textos de ticket/PDF.
class PantallaConfigEmpresa extends StatefulWidget {
  const PantallaConfigEmpresa({super.key, this.embebida = false});

  /// Indica si la vista está embebida dentro de un `TabBarView` / `Scaffold` padre.
  final bool embebida;

  @override
  State<PantallaConfigEmpresa> createState() => _PantallaConfigEmpresaState();
}

class _PantallaConfigEmpresaState extends State<PantallaConfigEmpresa> {
  static const List<String> _monedas = ['PEN', 'USD'];

  final _formKey = GlobalKey<FormState>();
  final _rucCtrl = TextEditingController();
  final _razonCtrl = TextEditingController();
  final _dirCtrl = TextEditingController();
  final _telCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _logoUrlCtrl = TextEditingController();
  final _ticketHeaderCtrl = TextEditingController();
  final _ticketFooterCtrl = TextEditingController();
  final _pdfTerminosCtrl = TextEditingController();
  final _igvCtrl = TextEditingController(text: '18');

  BusinessProfile? _perfil;
  File? _logoFile;
  String _moneda = 'PEN';
  bool _loading = true;
  bool _guardando = false;
  bool _buscandoRuc = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final perfil = await ServicioEmpresaSupabase.obtenerPerfil();
      final local = await ServicioDbLocal.getEmpresaConfig();
      final cfg = local ?? await _cargarRemotoSeguro();
      _poblarControladores(perfil, cfg);
      if (mounted) setState(() => _perfil = perfil);
    } catch (e) {
      RegistroApp.warn('Error cargando configuración de empresa',
          tag: 'CONFIG', error: e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Map<String, dynamic>?> _cargarRemotoSeguro() async {
    try {
      return await ServicioBackend.getConfiguracionEmpresa();
    } catch (e) {
      RegistroApp.warn('Fallback remoto empresa_config omitido',
          tag: 'CONFIG', error: e);
      return null;
    }
  }

  void _poblarControladores(
    BusinessProfile? perfil,
    Map<String, dynamic>? cfg,
  ) {
    _rucCtrl.text = _primeroNoVacio([perfil?.ruc, cfg?['ruc']]);
    _razonCtrl.text =
        _primeroNoVacio([perfil?.razonSocial, cfg?['razon_social']]);
    _dirCtrl.text = _primeroNoVacio([perfil?.direccion, cfg?['direccion']]);
    _telCtrl.text = _primeroNoVacio([perfil?.celular, cfg?['telefono']]);
    _emailCtrl.text = _primeroNoVacio([perfil?.email, cfg?['email']]);
    _logoUrlCtrl.text = _primeroNoVacio([perfil?.logoUrl, cfg?['logo_url']]);
    _ticketHeaderCtrl.text = _primeroNoVacio([
      cfg?['ticket_header'],
      perfil?.nombreComercial,
    ]);
    _ticketFooterCtrl.text = _primeroNoVacio([cfg?['ticket_footer']]);
    _pdfTerminosCtrl.text = _primeroNoVacio([cfg?['pdf_terminos']]);

    final monedaCargada = perfil?.moneda.toUpperCase() ?? 'PEN';
    _moneda = _monedas.contains(monedaCargada) ? monedaCargada : 'PEN';
    final igvPct = ((perfil?.igvRate ?? 0.18) * 100);
    _igvCtrl.text =
        igvPct % 1 == 0 ? igvPct.toInt().toString() : igvPct.toStringAsFixed(2);
  }

  String _primeroNoVacio(List<Object?> valores) {
    for (final v in valores) {
      final texto = v?.toString().trim() ?? '';
      if (texto.isNotEmpty) return texto;
    }
    return '';
  }

  Future<void> _pickLogo() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file != null && mounted) {
      setState(() => _logoFile = File(file.path));
    }
  }

  Future<void> _consultarRucSunat() async {
    final ruc = _rucCtrl.text.trim();
    if (ruc.length != 11 || _buscandoRuc) return;
    setState(() => _buscandoRuc = true);
    try {
      final res = await ServicioBusquedaDocumento().lookup(ruc);
      if (!mounted) return;
      if (res.nombre.isNotEmpty) {
        _razonCtrl.text = res.nombre;
        if (res.direccion != null && res.direccion!.trim().isNotEmpty) {
          _dirCtrl.text = res.direccion!.trim();
        }
        setState(() {});
        _mostrarSnack('Datos SUNAT cargados automáticamente',
            color: TokensColor.primario);
      }
    } catch (e) {
      RegistroApp.warn('Error consultando RUC en SUNAT',
          tag: 'CONFIG', error: e);
      if (mounted) _mostrarSnack('No se pudo consultar RUC: $e');
    } finally {
      if (mounted) setState(() => _buscandoRuc = false);
    }
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate() || _guardando) return;
    setState(() => _guardando = true);
    try {
      final perfil = _construirPerfil();
      final localMap = _construirMapaLocal(perfil);

      await ServicioDbLocal.upsertEmpresaConfig(localMap);
      final okRemoto = await ServicioEmpresaSupabase.actualizarPerfil(perfil);
      await _sincronizarComprobantesRemoto(localMap);

      if (!mounted) return;
      setState(() => _perfil = perfil);
      _mostrarSnack(
        okRemoto
            ? 'Configuración de empresa guardada y sincronizada'
            : 'Guardado local OK (sin conexión para sincronizar)',
        color: okRemoto ? TokensColor.exito : TokensColor.advertencia,
      );
    } catch (e) {
      RegistroApp.error('Error guardando configuración de empresa',
          tag: 'CONFIG', error: e);
      if (mounted) {
        _mostrarSnack('Error al guardar configuración',
            color: TokensColor.error);
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  BusinessProfile _construirPerfil() {
    final igvPct = double.tryParse(_igvCtrl.text.trim()) ?? 18.0;
    final header = _ticketHeaderCtrl.text.trim();
    return BusinessProfile(
      id: _perfil?.id ?? '1',
      ruc: _rucCtrl.text.trim(),
      razonSocial: _razonCtrl.text.trim(),
      nombreComercial: header.isEmpty ? _perfil?.nombreComercial : header,
      direccion: _textoONull(_dirCtrl.text),
      celular: _textoONull(_telCtrl.text),
      email: _textoONull(_emailCtrl.text),
      logoUrl: _textoONull(_logoUrlCtrl.text),
      moneda: _moneda,
      cajaEnabled: _perfil?.cajaEnabled ?? false,
      igvRate: (igvPct / 100.0).clamp(0.0, 1.0),
    );
  }

  Map<String, dynamic> _construirMapaLocal(BusinessProfile perfil) {
    return {
      'id': int.tryParse(perfil.id) ?? 1,
      'logo_url': perfil.logoUrl ?? _logoFile?.path,
      'ruc': perfil.ruc,
      'razon_social': perfil.razonSocial,
      'direccion': perfil.direccion ?? '',
      'telefono': perfil.celular ?? '',
      'ticket_header': _ticketHeaderCtrl.text.trim(),
      'ticket_footer': _ticketFooterCtrl.text.trim(),
      'pdf_terminos': _pdfTerminosCtrl.text.trim(),
    };
  }

  Future<void> _sincronizarComprobantesRemoto(
    Map<String, dynamic> localMap,
  ) async {
    try {
      await ServicioBackend.upsertConfiguracionEmpresa(localMap);
    } catch (e) {
      RegistroApp.warn('No se sincronizaron textos de comprobantes remoto',
          tag: 'CONFIG', error: e);
    }
  }

  String? _textoONull(String raw) {
    final limpio = raw.trim();
    return limpio.isEmpty ? null : limpio;
  }

  void _mostrarSnack(String mensaje, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: color),
    );
  }

  @override
  void dispose() {
    _rucCtrl.dispose();
    _razonCtrl.dispose();
    _dirCtrl.dispose();
    _telCtrl.dispose();
    _emailCtrl.dispose();
    _logoUrlCtrl.dispose();
    _ticketHeaderCtrl.dispose();
    _ticketFooterCtrl.dispose();
    _pdfTerminosCtrl.dispose();
    _igvCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ServicioSesion().rol != RolesApp.admin) {
      return _buildAccesoRestringido();
    }
    if (_loading) return _buildCargando();
    final tema = Theme.of(context);
    final contenido = SafeArea(
      top: !widget.embebida,
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          children: [
            _buildSeccionLogo(),
            const SizedBox(height: 24),
            _buildTituloSeccion('IDENTIDAD CORPORATIVA'),
            const SizedBox(height: 16),
            ..._buildCamposIdentidad(),
            const SizedBox(height: 8),
            _buildTituloSeccion('FISCAL Y MONEDA'),
            const SizedBox(height: 16),
            _buildCamposFiscalMoneda(),
            const SizedBox(height: 8),
            _buildTituloSeccion('COMPROBANTES Y TICKET'),
            const SizedBox(height: 16),
            ..._buildCamposComprobantes(),
            const SizedBox(height: 16),
            _buildBotonGuardar(),
            const SizedBox(height: 24),
            _buildTituloSeccion('PREVISUALIZACIÓN DE TICKET'),
            const SizedBox(height: 12),
            _buildPreviewTicket(),
          ],
        ),
      ),
    );

    if (widget.embebida) return contenido;

    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: _buildAppBar(),
      body: contenido,
    );
  }

  Widget _buildAccesoRestringido() {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final contenido = Center(
      child: Text(
        'Solo administradores pueden configurar el negocio.',
        style: TextStyle(color: cs.onSurfaceVariant),
        textAlign: TextAlign.center,
      ),
    );

    if (widget.embebida) {
      return SafeArea(top: false, child: contenido);
    }

    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text('Acceso restringido',
            style: TextStyle(color: cs.onSurface)),
        backgroundColor: cs.surface,
        iconTheme: IconThemeData(color: cs.onSurface),
      ),
      body: contenido,
    );
  }

  Widget _buildCargando() {
    const indicador = Center(child: CircularProgressIndicator());
    if (widget.embebida) {
      return const SafeArea(top: false, child: indicador);
    }
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: indicador,
    );
  }

  AppBar _buildAppBar() {
    final cs = Theme.of(context).colorScheme;
    return AppBar(
      title: Text(
        'Configuración de Empresa',
        style: TextStyle(
            color: cs.onSurface,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
            fontSize: 18),
      ),
      backgroundColor: cs.surface,
      elevation: 0,
    );
  }

  Widget _buildSeccionLogo() {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: cs.primaryContainer,
          backgroundImage: _logoFile != null ? FileImage(_logoFile!) : null,
          child: _logoFile == null
              ? Icon(Icons.business_center_outlined,
                  size: 34, color: cs.primary)
              : null,
        ),
        const SizedBox(width: 16),
        OutlinedButton.icon(
          onPressed: _pickLogo,
          icon: const Icon(Icons.upload_file_outlined, size: 18),
          label: const Text('Seleccionar logo'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: cs.primary,
            side: BorderSide(color: cs.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTituloSeccion(String titulo) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      titulo,
      style: TextStyle(
        color: cs.primary,
        fontWeight: FontWeight.w900,
        fontSize: 10,
        letterSpacing: 2.2,
      ),
    );
  }

  List<Widget> _buildCamposIdentidad() {
    return [
      _field(
        label: 'RUC / Identificación Fiscal',
        controller: _rucCtrl,
        icon: Icons.badge_outlined,
        keyboardType: TextInputType.number,
        onChanged: (v) {
          setState(() {});
          if (v.trim().length == 11) _consultarRucSunat();
        },
        suffixIcon: _buildSufijoSunat(),
        validator: _validarRuc,
      ),
      _field(
        label: 'Razón Social / Nombre Legal',
        controller: _razonCtrl,
        icon: Icons.business,
        onChanged: (_) => setState(() {}),
        validator: (v) =>
            (v ?? '').trim().isEmpty ? 'Razón Social requerida' : null,
      ),
      _field(
        label: 'Dirección Fiscal',
        controller: _dirCtrl,
        icon: Icons.location_on_outlined,
        onChanged: (_) => setState(() {}),
      ),
      Row(
        children: [
          Expanded(
            child: _field(
              label: 'Teléfono',
              controller: _telCtrl,
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _field(
              label: 'Email de Contacto',
              controller: _emailCtrl,
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: _validarEmail,
            ),
          ),
        ],
      ),
      _field(
        label: 'URL del Logo (Alta Resolución)',
        controller: _logoUrlCtrl,
        icon: Icons.link,
        keyboardType: TextInputType.url,
        helper: 'Ej: https://mi-empresa.com/logo.png',
      ),
    ];
  }

  Widget _buildSufijoSunat() {
    if (_buscandoRuc) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return IconButton(
      tooltip: 'Buscar en SUNAT',
      icon: Icon(Icons.search, color: Theme.of(context).colorScheme.primary),
      onPressed: _consultarRucSunat,
    );
  }

  Widget _buildCamposFiscalMoneda() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildSelectorMoneda()),
        const SizedBox(width: 12),
        Expanded(
          child: _field(
            label: 'IGV (%)',
            controller: _igvCtrl,
            icon: Icons.percent,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            validator: _validarIgv,
          ),
        ),
      ],
    );
  }

  Widget _buildSelectorMoneda() {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              'MONEDA',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 9,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: _moneda,
            dropdownColor: cs.surface,
            style: TextStyle(
                color: cs.onSurface, fontSize: 14, fontWeight: FontWeight.w600),
            decoration: _inputDecoration(icon: Icons.payments_outlined),
            items: _monedas
                .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _moneda = v);
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _buildCamposComprobantes() {
    return [
      _field(
        label: 'Nombre Comercial / Encabezado Ticket',
        controller: _ticketHeaderCtrl,
        icon: Icons.receipt_long_outlined,
        onChanged: (_) => setState(() {}),
      ),
      _field(
        label: 'Pie de Ticket',
        controller: _ticketFooterCtrl,
        icon: Icons.short_text,
        maxLines: 2,
        onChanged: (_) => setState(() {}),
      ),
      _field(
        label: 'Términos y Condiciones (PDF)',
        controller: _pdfTerminosCtrl,
        icon: Icons.description_outlined,
        maxLines: 4,
      ),
    ];
  }

  Widget _buildBotonGuardar() {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: _guardando ? null : _guardar,
        icon: Icon(Icons.save_as_outlined, color: cs.onPrimary),
        label: Text(
          _guardando ? 'GUARDANDO...' : 'GUARDAR Y SINCRONIZAR',
          style: TextStyle(
            color: cs.onPrimary,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          minimumSize: const Size.fromHeight(48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildPreviewTicket() {
    final cs = Theme.of(context).colorScheme;
    final header = _ticketHeaderCtrl.text.trim();
    final razon = _razonCtrl.text.trim();
    final dir = _dirCtrl.text.trim();
    final tel = _telCtrl.text.trim();
    final footer = _ticketFooterCtrl.text.trim();
    final lineas = <String>[
      if (header.isNotEmpty) header,
      if (razon.isNotEmpty) razon,
      'RUC: ${_rucCtrl.text.trim()}',
      if (dir.isNotEmpty) dir,
      if (tel.isNotEmpty) 'Tel: $tel',
      'Moneda: $_moneda | IGV: ${_igvCtrl.text.trim()}%',
      if (footer.isNotEmpty) footer,
    ];

    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          lineas.join('\n'),
          style: TextStyle(
              color: cs.onSurface, fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }

  String? _validarRuc(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'RUC requerido';
    if (value.length != 11) return 'RUC debe tener 11 dígitos';
    return null;
  }

  String? _validarEmail(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return null;
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
    return ok ? null : 'Email inválido';
  }

  String? _validarIgv(String? v) {
    final parsed = double.tryParse((v ?? '').trim());
    if (parsed == null || parsed < 0 || parsed > 100) {
      return 'IGV entre 0 y 100';
    }
    return null;
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    String? helper,
    Widget? suffixIcon,
    int maxLines = 1,
    void Function(String)? onChanged,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              label.toUpperCase(),
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 9,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
            onChanged: onChanged,
            maxLines: maxLines,
            style: TextStyle(
                color: cs.onSurface, fontSize: 14, fontWeight: FontWeight.w600),
            decoration: _inputDecoration(
              icon: icon,
              suffixIcon: suffixIcon,
              helper: helper,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required IconData icon,
    Widget? suffixIcon,
    String? helper,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      prefixIcon:
          Icon(icon, color: cs.primary.withValues(alpha: 0.7), size: 20),
      suffixIcon: suffixIcon,
      helperText: helper,
      helperStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 10),
      filled: true,
      fillColor: cs.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
      errorStyle: TextStyle(color: cs.error, fontSize: 10),
    );
  }
}
