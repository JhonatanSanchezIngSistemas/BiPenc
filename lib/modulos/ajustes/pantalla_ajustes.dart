import 'package:bipenc/modulos/ajustes/componentes/ajustes/acciones_ajustes.dart';
import 'package:bipenc/modulos/ajustes/componentes/ajustes/controladores_ajustes.dart';
import 'package:bipenc/modulos/ajustes/componentes/ajustes/dialogo_ayuda_whatsapp.dart';
import 'package:bipenc/modulos/ajustes/componentes/ajustes/seccion_datos_empresa.dart';
import 'package:bipenc/modulos/ajustes/componentes/ajustes/seccion_plantilla_pdf.dart';
import 'package:bipenc/modulos/ajustes/componentes/ajustes/seccion_plantilla_termica.dart';
import 'package:bipenc/modulos/ajustes/componentes/ajustes/seccion_seguridad_respaldo.dart';
import 'package:bipenc/modulos/ajustes/componentes/ajustes/vista_acceso_admin.dart';
import 'package:bipenc/servicios/servicio_seguridad.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Pantalla de configuración del negocio protegida por PIN administrativo.
class PantallaAjustes extends StatefulWidget {
  /// Crea la pantalla de ajustes del negocio.
  const PantallaAjustes({super.key, this.embebida = false});

  /// Indica si la vista está embebida dentro de un `TabBarView` / `Scaffold` padre.
  final bool embebida;

  @override
  State<PantallaAjustes> createState() => _PantallaAjustesState();
}

class _PantallaAjustesState extends State<PantallaAjustes> {
  final _securityService = ServicioSeguridad();
  final _formKey = GlobalKey<FormState>();
  final _controladores = ControladoresAjustes();

  bool _isAuthenticated = false;
  bool _isValidatingPin = false;
  bool _isLoading = true;
  bool _previewing = false;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    // Para simplificar, forzamos al usuario a poner el PIN al entrar.
    setState(() => _isLoading = false);
  }

  Future<void> _loadBusinessData() async {
    await _controladores.cargarDatosNegocio();
    if (mounted) setState(() {});
  }

  Future<void> _guardarConfiguracion() async {
    if (!_formKey.currentState!.validate()) return;
    await _controladores.guardarConfiguracion();
    if (!mounted) return;
    _mostrarSnackBar(
      'Configuración guardada exitosamente.',
      TokensColor.exito,
      negrita: true,
    );
    Navigator.pop(context);
  }

  Future<void> _generarBackup() async {
    try {
      final backupPath = await AccionesAjustes.generarBackupLocal();
      if (backupPath != null && mounted) {
        _mostrarSnackBar(
          'Respaldo en Frío creado en: $backupPath',
          TokensColor.exito,
          duration: const Duration(seconds: 4),
        );
      }
    } catch (e, st) {
      RegistroApp.error(
        'Error al generar backup local',
        tag: 'CONFIG',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      _mostrarSnackBar('Error al generar backup: $e', TokensColor.error);
    }
  }

  Future<void> _autenticarAdmin() async {
    if (_isValidatingPin) return;
    setState(() => _isValidatingPin = true);
    try {
      final esValido = await AccionesAjustes.validarPinAdmin(
        _controladores.pin.text,
        _securityService,
      );
      if (!mounted) return;
      if (esValido) {
        setState(() => _isAuthenticated = true);
        await _loadBusinessData();
      } else {
        _mostrarSnackBar(
          'PIN incorrecto o sin conexión para validar',
          TokensColor.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isValidatingPin = false);
    }
  }

  Future<void> _pickPdfLogo() async {
    final path = await AccionesAjustes.seleccionarLogoPdf();
    if (path == null) return;
    _controladores.pdfLogoPath.text = path;
    if (mounted) setState(() {});
  }

  Future<void> _previewPdf() async {
    if (_previewing) return;
    setState(() => _previewing = true);
    try {
      await AccionesAjustes.previsualizarPdfDemo();
    } catch (e, st) {
      RegistroApp.error(
        'Error generando vista previa PDF demo',
        tag: 'CONFIG',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      _mostrarSnackBar('Error generando PDF: $e', TokensColor.error);
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  Future<void> _probarDniApi() async {
    final url = _controladores.dniUrl.text.trim();
    final token = _controladores.dniToken.text.trim();
    if (url.isEmpty || token.isEmpty) {
      _mostrarSnackBar(
        'Configura URL y Token primero',
        TokensColor.advertencia,
      );
      return;
    }
    try {
      final nombre = await AccionesAjustes.probarConsultaDni();
      if (!mounted) return;
      _mostrarSnackBar(
        nombre != null ? 'OK: $nombre' : 'Sin respuesta / cache',
        nombre != null ? TokensColor.exito : TokensColor.advertencia,
      );
    } catch (e, st) {
      RegistroApp.error(
        'Error probando consulta de API DNI',
        tag: 'CONFIG',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      _mostrarSnackBar('Error consultando: $e', TokensColor.error);
    }
  }

  void _mostrarSnackBar(
    String mensaje,
    Color color, {
    bool negrita = false,
    Duration duration = const Duration(seconds: 4),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mensaje,
          style: negrita ? const TextStyle(fontWeight: FontWeight.bold) : null,
        ),
        backgroundColor: color,
        duration: duration,
      ),
    );
  }

  @override
  void dispose() {
    _controladores.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;

    if (_isLoading) {
      const indicador = Center(child: CircularProgressIndicator());
      return _envolver(tema, indicador);
    }

    if (!_isAuthenticated) {
      final vistaPin = VistaAccesoAdmin(
        pinController: _controladores.pin,
        validando: _isValidatingPin,
        onIngresar: _autenticarAdmin,
        onVerLogs: () => context.push('/debug/logs'),
      );
      return _envolver(
        tema,
        vistaPin,
        appBar: AppBar(
          title: const Text('Acceso Restringido'),
          backgroundColor: cs.surface,
        ),
      );
    }

    return _envolver(
      tema,
      _construirFormulario(),
      appBar: _construirAppBarPrincipal(cs),
    );
  }

  Widget _envolver(ThemeData tema, Widget cuerpo, {PreferredSizeWidget? appBar}) {
    if (widget.embebida) {
      return SafeArea(top: false, child: cuerpo);
    }
    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: appBar,
      body: cuerpo,
    );
  }

  AppBar _construirAppBarPrincipal(ColorScheme cs) {
    return AppBar(
      title: const Text('Configuración de Negocio'),
      backgroundColor: cs.surface,
      actions: [
        IconButton(
          tooltip: 'Ver logs de diagnóstico',
          icon: const Icon(Icons.bug_report_outlined),
          onPressed: () => context.push('/debug/logs'),
        ),
        IconButton(
          tooltip: 'Series y correlativos',
          icon: const Icon(Icons.confirmation_number_outlined),
          onPressed: () => context.push('/settings/correlativos'),
        ),
      ],
    );
  }

  Widget _construirFormulario() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SeccionDatosEmpresa(controladores: _controladores),
            const SizedBox(height: 16),
            SeccionPlantillaTermica(controladores: _controladores),
            const SizedBox(height: 16),
            SeccionPlantillaPdf(
              controladores: _controladores,
              previsualizando: _previewing,
              onToggleQr: (v) => setState(() => _controladores.pdfShowQr = v),
              onCargarLogo: _pickPdfLogo,
              onProbarDni: _probarDniApi,
              onPrevisualizarPdf: _previewPdf,
            ),
            const SizedBox(height: 24),
            _construirBotonGuardar(),
            const SizedBox(height: 16),
            SeccionSeguridadRespaldo(
              soloWifi: _controladores.soloWifi,
              onToggleSoloWifi: (v) =>
                  setState(() => _controladores.soloWifi = v),
              onGenerarBackup: _generarBackup,
              onMostrarAyudaWhatsApp: () => mostrarDialogoAyudaWhatsApp(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirBotonGuardar() {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onPressed: _guardarConfiguracion,
      icon: const Icon(Icons.save),
      label: const Text(
        'Guardar Configuración',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    );
  }
}
