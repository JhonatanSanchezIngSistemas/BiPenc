import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bipenc/datos/modelos/configuracion_negocio.dart';

/// Administra los controladores de cabecera, preferencias de papel/codificación
/// y persistencia local de la impresora Bluetooth seleccionada.
class ImpresoraPreferencias {
  /// Páginas de código soportadas para impresión térmica ESC/POS.
  static const List<String> codePages = ['CP1252'];

  /// Anchos de papel soportados en milímetros.
  static const List<String> paperSizes = ['80', '58'];

  static const List<String> _printerHints = [
    'printer',
    'print',
    'thermal',
    'e802',
    '80mm',
    'xprinter',
    'rpp',
    'mtp',
    'pt-',
    'pt210',
    'pos',
    'xp-',
    'epson',
    'tm-',
    'esc',
    'rp-',
    'mpt',
  ];

  final TextEditingController nombre = TextEditingController();
  final TextEditingController ruc = TextEditingController();
  final TextEditingController direccion = TextEditingController();
  final TextEditingController telefono = TextEditingController();
  final TextEditingController serie = TextEditingController();

  /// Página de código activa para caracteres especiales.
  String selectedCodePage = 'CP1252';

  /// Ancho de papel activo (`80` o `58`).
  String selectedPaperSize = '80';

  /// Dirección MAC de la impresora guardada actualmente.
  String? savedMac;

  /// Carga los valores persistidos de impresora y cabecera desde preferencias.
  Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final def = ConfiguracionNegocio.defaultConfig();
    savedMac = prefs.getString('printer_mac');
    nombre.text = prefs.getString('biz_nombre') ?? def.nombre;
    ruc.text = prefs.getString('biz_ruc') ?? def.ruc;
    direccion.text = prefs.getString('biz_dir') ?? def.direccion;
    telefono.text = prefs.getString('thermal_tel') ??
        prefs.getString('biz_tel') ??
        def.telefono;
    serie.text = prefs.getString('biz_serie') ?? def.serie;
    selectedCodePage =
        prefs.getString('thermal_code_page')?.toUpperCase() ?? 'CP1252';
    selectedPaperSize =
        (prefs.getString('thermal_paper_size') ?? '80').trim();
  }

  /// Guarda los campos de cabecera del ticket y parámetros de papel.
  Future<void> guardarCabecera() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('biz_nombre', nombre.text.trim());
    await prefs.setString('biz_ruc', ruc.text.trim());
    await prefs.setString('biz_dir', direccion.text.trim());
    await prefs.setString('biz_tel', telefono.text.trim());
    await prefs.setString('thermal_tel', telefono.text.trim());
    final serieTexto = serie.text.trim();
    await prefs.setString(
      'biz_serie',
      serieTexto.isEmpty ? 'B001' : serieTexto.toUpperCase(),
    );
    await prefs.setString('thermal_code_page', selectedCodePage);
    await prefs.setString('thermal_paper_size', selectedPaperSize);
  }

  /// Persiste la dirección MAC y el nombre de la impresora seleccionada.
  Future<void> guardarImpresora(BluetoothInfo device) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('printer_mac', device.macAdress);
    await prefs.setString('printer_name', device.name);
    savedMac = device.macAdress;
  }

  /// Indica si el nombre del dispositivo Bluetooth coincide con impresoras típicas.
  static bool esPosibleImpresora(BluetoothInfo device) {
    final name = device.name.toLowerCase();
    return _printerHints.any(name.contains);
  }

  /// Libera todos los [TextEditingController] administrados.
  void dispose() {
    nombre.dispose();
    ruc.dispose();
    direccion.dispose();
    telefono.dispose();
    serie.dispose();
  }
}
