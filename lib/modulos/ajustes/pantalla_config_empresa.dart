import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_busqueda_documento.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_sesion.dart';
import 'package:bipenc/servicios/supabase/servicio_empresa_remoto.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

import 'componentes/empresa/empresa_campos_ui.dart';
import 'componentes/empresa/empresa_controladores.dart';
import 'componentes/empresa/empresa_secciones.dart';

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
  final _formKey = GlobalKey<FormState>();
  final _ctrl = EmpresaControladores();

  BusinessProfile? _perfil;
  File? _logoFile;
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
      _ctrl.poblar(perfil, cfg);
      if (mounted) setState(() => _perfil = perfil);
    } catch (e) {
      RegistroApp.warn(
        'Error cargando configuración de empresa',
        tag: 'CONFIG',
        error: e,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Map<String, dynamic>?> _cargarRemotoSeguro() async {
    try {
      return await ServicioBackend.getConfiguracionEmpresa();
    } catch (e) {
      RegistroApp.warn(
        'Fallback remoto empresa_config omitido',
        tag: 'CONFIG',
        error: e,
      );
      return null;
    }
  }

  Future<void> _pickLogo() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file != null && mounted) {
      setState(() => _logoFile = File(file.path));
    }
  }

  Future<void> _consultarRucSunat() async {
    final ruc = _ctrl.ruc.text.trim();
    if (ruc.length != 11 || _buscandoRuc) return;
    setState(() => _buscandoRuc = true);
    try {
      final res = await ServicioBusquedaDocumento().lookup(ruc);
      if (!mounted) return;
      _aplicarResultadoSunat(res);
    } catch (e) {
      RegistroApp.warn(
        'Error consultando RUC en SUNAT',
        tag: 'CONFIG',
        error: e,
      );
      if (mounted) _mostrarSnack('No se pudo consultar RUC: $e');
    } finally {
      if (mounted) setState(() => _buscandoRuc = false);
    }
  }

  void _aplicarResultadoSunat(ResultadoBusquedaDocumento res) {
    if (res.nombre.isEmpty) return;
    _ctrl.razon.text = res.nombre;
    final direccion = res.direccion?.trim();
    if (direccion != null && direccion.isNotEmpty) {
      _ctrl.direccion.text = direccion;
    }
    setState(() {});
    _mostrarSnack(
      'Datos SUNAT cargados automáticamente',
      color: TokensColor.primario,
    );
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate() || _guardando) return;
    setState(() => _guardando = true);
    try {
      final perfil = _ctrl.construirPerfil(_perfil);
      final localMap = _ctrl.construirMapaLocal(
        perfil,
        rutaLogoLocal: _logoFile?.path,
      );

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
      RegistroApp.error(
        'Error guardando configuración de empresa',
        tag: 'CONFIG',
        error: e,
      );
      if (mounted) {
        _mostrarSnack(
          'Error al guardar configuración',
          color: TokensColor.error,
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _sincronizarComprobantesRemoto(
    Map<String, dynamic> localMap,
  ) async {
    try {
      await ServicioBackend.upsertConfiguracionEmpresa(localMap);
    } catch (e) {
      RegistroApp.warn(
        'No se sincronizaron textos de comprobantes remoto',
        tag: 'CONFIG',
        error: e,
      );
    }
  }

  void _mostrarSnack(String mensaje, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: color),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ServicioSesion().rol != RolesApp.admin) {
      return EstadoAccesoRestringidoEmpresa(embebida: widget.embebida);
    }
    if (_loading) {
      return EstadoCargandoEmpresa(embebida: widget.embebida);
    }
    final contenido = _buildFormulario();
    if (widget.embebida) return contenido;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: _buildAppBar(),
      body: contenido,
    );
  }

  Widget _buildFormulario() {
    return SafeArea(
      top: !widget.embebida,
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          children: [
            SeccionLogoEmpresa(
              logoFile: _logoFile,
              onSeleccionarLogo: _pickLogo,
            ),
            const SizedBox(height: 24),
            const TituloSeccionEmpresa(titulo: 'IDENTIDAD CORPORATIVA'),
            const SizedBox(height: 16),
            SeccionIdentidadEmpresa(
              ctrl: _ctrl,
              buscandoRuc: _buscandoRuc,
              onCambioCampo: () => setState(() {}),
              onConsultarRuc: _consultarRucSunat,
            ),
            const SizedBox(height: 8),
            const TituloSeccionEmpresa(titulo: 'FISCAL Y MONEDA'),
            const SizedBox(height: 16),
            SeccionFiscalMonedaEmpresa(
              ctrl: _ctrl,
              onCambioMoneda: (v) => setState(() => _ctrl.moneda = v),
              onCambioCampo: () => setState(() {}),
            ),
            const SizedBox(height: 8),
            const TituloSeccionEmpresa(titulo: 'COMPROBANTES Y TICKET'),
            const SizedBox(height: 16),
            SeccionComprobantesEmpresa(
              ctrl: _ctrl,
              onCambioCampo: () => setState(() {}),
            ),
            const SizedBox(height: 16),
            BotonGuardarEmpresa(guardando: _guardando, onPressed: _guardar),
            const SizedBox(height: 24),
            const TituloSeccionEmpresa(titulo: 'PREVISUALIZACIÓN DE TICKET'),
            const SizedBox(height: 12),
            PreviewTicketEmpresa(ctrl: _ctrl),
          ],
        ),
      ),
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
          fontSize: 18,
        ),
      ),
      backgroundColor: cs.surface,
      elevation: 0,
    );
  }
}
