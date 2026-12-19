import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../utilidades/registro_app.dart';

class BusinessProfile {
  final String id;
  final String ruc;
  final String razonSocial;
  final String? nombreComercial;
  final String? direccion;
  final String? celular;
  final String? email;
  final String? logoUrl;
  final String moneda;
  final bool cajaEnabled;
  final double igvRate;

  BusinessProfile({
    required this.id,
    required this.ruc,
    required this.razonSocial,
    this.nombreComercial,
    this.direccion,
    this.celular,
    this.email,
    this.logoUrl,
    this.moneda = 'PEN',
    this.cajaEnabled = false,
    this.igvRate = 0.18,
  });

  factory BusinessProfile.fromJson(Map<String, dynamic> json) {
    return BusinessProfile(
      id: (json['id'] ?? 1).toString(),
      ruc: (json['ruc'] ?? '').toString(),
      razonSocial: (json['razon_social'] ?? '').toString(),
      nombreComercial: json['nombre_comercial'] ?? json['ticket_header'],
      direccion: json['direccion'],
      celular: json['celular'] ?? json['telefono'],
      email: json['email'],
      logoUrl: json['logo_url'],
      moneda: json['moneda'] ?? 'PEN',
      cajaEnabled: json['caja_enabled'] == true,
      igvRate: json['igv_rate'] != null
          ? (json['igv_rate'] as num).toDouble()
          : 0.18,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': int.tryParse(id) ?? 1,
    'ruc': ruc,
    'razon_social': razonSocial,
    'nombre_comercial': nombreComercial,
    'direccion': direccion,
    'telefono': celular,
    'celular': celular,
    'email': email,
    'logo_url': logoUrl,
    'ticket_header': nombreComercial ?? razonSocial,
    'moneda': moneda,
  };
}

/// Servicio dedicado exclusivamente a la gestión del perfil de empresa en Supabase (tabla empresa_config).
///
/// Se nombra [ServicioEmpresaSupabase] para evitar colisiones con [ServicioConfiguracion].
class ServicioEmpresaSupabase {
  static SupabaseClient get _client => Supabase.instance.client;

  /// Obtiene la configuración de empresa (empresa_config)
  static Future<BusinessProfile?> obtenerPerfil() async {
    try {
      final res = await _client
          .from('empresa_config')
          .select('id, ruc, razon_social, nombre_comercial, direccion, '
                  'celular, telefono, email, logo_url, moneda, ticket_header, '
                  'caja_enabled, igv_rate')
          .maybeSingle()
          .timeout(const Duration(seconds: 5));
      if (res == null) return await obtenerLocal();
      final perfil = BusinessProfile.fromJson(res);
      await sincronizarLocal(perfil);
      return perfil;
    } catch (e) {
      RegistroApp.warn('empresa_config offline, usando caché local',
          tag: 'CONFIG', error: e);
      return await obtenerLocal();
    }
  }

  static Future<BusinessProfile?> obtenerLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('cached_empresa_config_v1');
      if (raw == null || raw.isEmpty) return null;
      return BusinessProfile.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (e, st) {
      RegistroApp.warn(
        'Error leyendo caché local de empresa_config',
        tag: 'CONFIG',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// Actualiza la configuración de empresa (Solo Admin vía RLS)
  static Future<bool> actualizarPerfil(BusinessProfile perfil) async {
    try {
      await _client
          .from('empresa_config')
          .upsert(perfil.toJson());
      await sincronizarLocal(perfil);
      return true;
    } catch (e) {
      RegistroApp.error('Error al actualizar empresa_config', tag: 'CONFIG', error: e);
      return false;
    }
  }

  /// Persiste los datos de empresa en SharedPreferences para uso offline en tickets.
  static Future<void> sincronizarLocal(BusinessProfile perfil) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cached_empresa_config_v1', jsonEncode(perfil.toJson()));
      await prefs.setString('biz_nombre', perfil.nombreComercial ?? perfil.razonSocial);
      await prefs.setString('biz_ruc', perfil.ruc);
      if (perfil.direccion != null && perfil.direccion!.isNotEmpty) {
        await prefs.setString('biz_dir', perfil.direccion!);
      }
      final tel = perfil.celular ?? perfil.toJson()['telefono'];
      if (tel != null && tel.toString().isNotEmpty) {
        await prefs.setString('biz_tel', tel.toString());
      }
      await _cacheConfigFlags(prefs, perfil);
    } catch (e) {
      RegistroApp.warn('No se pudo cachear empresa_config local: $e', tag: 'CONFIG');
    }
  }

  static Future<void> _cacheConfigFlags(
    SharedPreferences prefs,
    BusinessProfile perfil,
  ) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await prefs.setDouble('store_igv_rate', perfil.igvRate);
    await prefs.setInt('store_config_ts', nowMs);
    await prefs.setBool('empresa_caja_enabled', perfil.cajaEnabled);
    await prefs.setInt('empresa_caja_enabled_ts', nowMs);
  }
}
