import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Agrupa y gestiona el ciclo de vida y persistencia de los controles
/// del formulario de configuración del negocio.
class ControladoresAjustes {
  /// Nombre comercial del negocio.
  final nombre = TextEditingController();

  /// RUC o NIT del negocio.
  final ruc = TextEditingController();

  /// Dirección fiscal o comercial.
  final dir = TextEditingController();

  /// Teléfono o WhatsApp de contacto.
  final tel = TextEditingController();

  /// Mensaje de despedida general.
  final msg = TextEditingController();

  /// PIN ingresado en la compuerta de acceso administrativo.
  final pin = TextEditingController();

  /// Nombre mostrado en la plantilla térmica.
  final thermalNombre = TextEditingController();

  /// RUC mostrado en la plantilla térmica.
  final thermalRuc = TextEditingController();

  /// Dirección mostrada en la plantilla térmica.
  final thermalDir = TextEditingController();

  /// Teléfono mostrado en la plantilla térmica.
  final thermalTel = TextEditingController();

  /// Mensaje final de la plantilla térmica.
  final thermalMsg = TextEditingController();

  /// Nombre mostrado en la plantilla PDF A4.
  final pdfNombre = TextEditingController();

  /// RUC mostrado en la plantilla PDF A4.
  final pdfRuc = TextEditingController();

  /// Dirección mostrada en la plantilla PDF A4.
  final pdfDir = TextEditingController();

  /// Texto de pie de página para el PDF A4.
  final pdfFooter = TextEditingController();

  /// Autor o firma mostrada en el PDF A4.
  final pdfAutor = TextEditingController();

  /// Ruta local opcional del logo para el PDF A4.
  final pdfLogoPath = TextEditingController();

  /// Frase de calidad o servicio del PDF A4.
  final pdfTagline = TextEditingController();

  /// Teléfono o WhatsApp mostrado en el PDF A4.
  final pdfTel = TextEditingController();

  /// Endpoint de la API externa de consulta DNI.
  final dniUrl = TextEditingController();

  /// Token Bearer de autenticación para la API DNI.
  final dniToken = TextEditingController();

  /// Restringe subidas de fotos y respaldos a conexiones Wi-Fi.
  bool soloWifi = true;

  /// Bandera interna de modo prueba persistida en preferencias.
  bool modoPrueba = false;

  /// Define si el comprobante PDF incluye código QR.
  bool pdfShowQr = true;

  List<TextEditingController> get _todos => [
        nombre,
        ruc,
        dir,
        tel,
        msg,
        pin,
        thermalNombre,
        thermalRuc,
        thermalDir,
        thermalTel,
        thermalMsg,
        pdfNombre,
        pdfRuc,
        pdfDir,
        pdfFooter,
        pdfAutor,
        pdfLogoPath,
        pdfTagline,
        pdfTel,
        dniUrl,
        dniToken,
      ];

  /// Carga los valores guardados desde [SharedPreferences] usando
  /// [ConfiguracionNegocio.defaultConfig] como respaldo inicial.
  Future<void> cargarDatosNegocio() async {
    final prefs = await SharedPreferences.getInstance();
    final def = ConfiguracionNegocio.defaultConfig();
    _cargarNegocio(prefs, def);
    _cargarTermica(prefs);
    _cargarPdf(prefs);
    _cargarExtras(prefs);
  }

  /// Persiste todos los campos y banderas en [SharedPreferences].
  Future<void> guardarConfiguracion() async {
    final prefs = await SharedPreferences.getInstance();
    await _guardarNegocio(prefs);
    await _guardarTermica(prefs);
    await _guardarPdf(prefs);
    await _guardarExtras(prefs);
  }

  /// Libera todos los controladores de texto registrados.
  void dispose() {
    for (final ctrl in _todos) {
      ctrl.dispose();
    }
  }

  void _cargarNegocio(SharedPreferences prefs, ConfiguracionNegocio def) {
    nombre.text = prefs.getString('biz_nombre') ?? def.nombre;
    ruc.text = prefs.getString('biz_ruc') ?? def.ruc;
    dir.text = prefs.getString('biz_dir') ?? def.direccion;
    tel.text = prefs.getString('biz_tel') ?? def.telefono;
    msg.text = prefs.getString('biz_msg') ?? def.mensajeDespedida;
  }

  void _cargarTermica(SharedPreferences prefs) {
    thermalNombre.text = prefs.getString('thermal_nombre') ?? nombre.text;
    thermalRuc.text = prefs.getString('thermal_ruc') ?? ruc.text;
    thermalDir.text = prefs.getString('thermal_dir') ?? dir.text;
    thermalTel.text = prefs.getString('thermal_tel') ?? tel.text;
    thermalMsg.text = prefs.getString('thermal_msg') ?? msg.text;
  }

  void _cargarPdf(SharedPreferences prefs) {
    pdfNombre.text = prefs.getString('pdf_nombre') ?? nombre.text;
    pdfRuc.text = prefs.getString('pdf_ruc') ?? ruc.text;
    pdfDir.text = prefs.getString('pdf_dir') ?? dir.text;
    pdfFooter.text =
        prefs.getString('pdf_footer') ?? '¡GRACIAS POR SU PREFERENCIA!';
    pdfAutor.text = prefs.getString('pdf_autor') ?? '';
    pdfLogoPath.text = prefs.getString('pdf_logo_path') ?? '';
    pdfTagline.text = prefs.getString('pdf_tagline') ?? 'Calidad y Servicio';
    pdfTel.text = prefs.getString('pdf_tel') ?? tel.text;
    pdfShowQr = prefs.getBool('pdf_show_qr') ?? true;
  }

  void _cargarExtras(SharedPreferences prefs) {
    dniUrl.text = prefs.getString('dni_api_url') ?? '';
    dniToken.text = prefs.getString('dni_api_token') ?? '';
    soloWifi = prefs.getBool('sync_solo_wifi') ?? true;
    modoPrueba = prefs.getBool('modo_prueba_flag') ?? false;
  }

  Future<void> _guardarNegocio(SharedPreferences prefs) async {
    await prefs.setString('biz_nombre', nombre.text);
    await prefs.setString('biz_ruc', ruc.text);
    await prefs.setString('biz_dir', dir.text);
    await prefs.setString('biz_tel', tel.text);
    await prefs.setString('biz_msg', msg.text);
    await prefs.setBool('sync_solo_wifi', soloWifi);
    await prefs.setBool('modo_prueba_flag', modoPrueba);
  }

  Future<void> _guardarTermica(SharedPreferences prefs) async {
    await prefs.setString('thermal_nombre', thermalNombre.text.trim());
    await prefs.setString('thermal_ruc', thermalRuc.text.trim());
    await prefs.setString('thermal_dir', thermalDir.text.trim());
    await prefs.setString('thermal_tel', thermalTel.text.trim());
    await prefs.setString('thermal_msg', thermalMsg.text.trim());
  }

  Future<void> _guardarPdf(SharedPreferences prefs) async {
    await prefs.setString('pdf_nombre', pdfNombre.text.trim());
    await prefs.setString('pdf_ruc', pdfRuc.text.trim());
    await prefs.setString('pdf_dir', pdfDir.text.trim());
    await prefs.setString('pdf_footer', pdfFooter.text.trim());
    await prefs.setString('pdf_autor', pdfAutor.text.trim());
    await prefs.setString('pdf_logo_path', pdfLogoPath.text.trim());
    await prefs.setString('pdf_tagline', pdfTagline.text.trim());
    await prefs.setString('pdf_tel', pdfTel.text.trim());
    await prefs.setBool('pdf_show_qr', pdfShowQr);
  }

  Future<void> _guardarExtras(SharedPreferences prefs) async {
    await prefs.setString('dni_api_url', dniUrl.text.trim());
    await prefs.setString('dni_api_token', dniToken.text.trim());
  }
}
