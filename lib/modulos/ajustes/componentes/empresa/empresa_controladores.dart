import 'package:flutter/material.dart';

import 'package:bipenc/servicios/supabase/servicio_empresa_remoto.dart';

/// Agrupa los controladores, moneda seleccionada y reglas de mapeo/validación
/// del formulario de configuración de empresa.
class EmpresaControladores {
  /// Monedas soportadas por el perfil fiscal.
  static const List<String> monedas = ['PEN', 'USD'];

  final TextEditingController ruc = TextEditingController();
  final TextEditingController razon = TextEditingController();
  final TextEditingController direccion = TextEditingController();
  final TextEditingController telefono = TextEditingController();
  final TextEditingController email = TextEditingController();
  final TextEditingController logoUrl = TextEditingController();
  final TextEditingController ticketHeader = TextEditingController();
  final TextEditingController ticketFooter = TextEditingController();
  final TextEditingController pdfTerminos = TextEditingController();
  final TextEditingController igv = TextEditingController(text: '18');

  /// Moneda activa del negocio (`PEN` o `USD`).
  String moneda = 'PEN';

  /// Rellena los campos a partir del perfil remoto y la configuración local.
  void poblar(BusinessProfile? perfil, Map<String, dynamic>? cfg) {
    ruc.text = _primeroNoVacio([perfil?.ruc, cfg?['ruc']]);
    razon.text = _primeroNoVacio([perfil?.razonSocial, cfg?['razon_social']]);
    direccion.text = _primeroNoVacio([perfil?.direccion, cfg?['direccion']]);
    telefono.text = _primeroNoVacio([perfil?.celular, cfg?['telefono']]);
    email.text = _primeroNoVacio([perfil?.email, cfg?['email']]);
    logoUrl.text = _primeroNoVacio([perfil?.logoUrl, cfg?['logo_url']]);
    ticketHeader.text = _primeroNoVacio([
      cfg?['ticket_header'],
      perfil?.nombreComercial,
    ]);
    ticketFooter.text = _primeroNoVacio([cfg?['ticket_footer']]);
    pdfTerminos.text = _primeroNoVacio([cfg?['pdf_terminos']]);
    _poblarFiscal(perfil);
  }

  void _poblarFiscal(BusinessProfile? perfil) {
    final monedaCargada = perfil?.moneda.toUpperCase() ?? 'PEN';
    moneda = monedas.contains(monedaCargada) ? monedaCargada : 'PEN';
    final igvPct = ((perfil?.igvRate ?? 0.18) * 100);
    igv.text =
        igvPct % 1 == 0 ? igvPct.toInt().toString() : igvPct.toStringAsFixed(2);
  }

  /// Construye la instancia de [BusinessProfile] lista para persistir.
  BusinessProfile construirPerfil(BusinessProfile? actual) {
    final igvPct = double.tryParse(igv.text.trim()) ?? 18.0;
    final header = ticketHeader.text.trim();
    return BusinessProfile(
      id: actual?.id ?? '1',
      ruc: ruc.text.trim(),
      razonSocial: razon.text.trim(),
      nombreComercial: header.isEmpty ? actual?.nombreComercial : header,
      direccion: _textoONull(direccion.text),
      celular: _textoONull(telefono.text),
      email: _textoONull(email.text),
      logoUrl: _textoONull(logoUrl.text),
      moneda: moneda,
      cajaEnabled: actual?.cajaEnabled ?? false,
      igvRate: (igvPct / 100.0).clamp(0.0, 1.0),
    );
  }

  /// Construye el mapa de `empresa_config` para almacenamiento local/remoto.
  Map<String, dynamic> construirMapaLocal(
    BusinessProfile perfil, {
    String? rutaLogoLocal,
  }) {
    return {
      'id': int.tryParse(perfil.id) ?? 1,
      'logo_url': perfil.logoUrl ?? rutaLogoLocal,
      'ruc': perfil.ruc,
      'razon_social': perfil.razonSocial,
      'direccion': perfil.direccion ?? '',
      'telefono': perfil.celular ?? '',
      'ticket_header': ticketHeader.text.trim(),
      'ticket_footer': ticketFooter.text.trim(),
      'pdf_terminos': pdfTerminos.text.trim(),
    };
  }

  /// Valida que el RUC esté presente y tenga exactamente 11 dígitos.
  static String? validarRuc(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'RUC requerido';
    if (value.length != 11) return 'RUC debe tener 11 dígitos';
    return null;
  }

  /// Valida el formato del email cuando se ingresa un valor no vacío.
  static String? validarEmail(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return null;
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
    return ok ? null : 'Email inválido';
  }

  /// Valida que el porcentaje de IGV sea numérico y esté entre 0 y 100.
  static String? validarIgv(String? v) {
    final parsed = double.tryParse((v ?? '').trim());
    if (parsed == null || parsed < 0 || parsed > 100) {
      return 'IGV entre 0 y 100';
    }
    return null;
  }

  /// Libera todos los [TextEditingController] administrados.
  void dispose() {
    ruc.dispose();
    razon.dispose();
    direccion.dispose();
    telefono.dispose();
    email.dispose();
    logoUrl.dispose();
    ticketHeader.dispose();
    ticketFooter.dispose();
    pdfTerminos.dispose();
    igv.dispose();
  }

  String _primeroNoVacio(List<Object?> valores) {
    for (final v in valores) {
      final texto = v?.toString().trim() ?? '';
      if (texto.isNotEmpty) return texto;
    }
    return '';
  }

  String? _textoONull(String raw) {
    final limpio = raw.trim();
    return limpio.isEmpty ? null : limpio;
  }
}
