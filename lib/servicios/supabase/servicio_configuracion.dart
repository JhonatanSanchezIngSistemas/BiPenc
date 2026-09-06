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

class ServicioConfiguracion {
  static SupabaseClient get _client => Supabase.instance.client;

  /// Obtiene la configuración de empresa (empresa_config)
  static Future<BusinessProfile?> obtenerPerfil() async {
    try {
      final res = await _client.from('empresa_config').select().maybeSingle();
      if (res == null) return null;
      return BusinessProfile.fromJson(res);
    } catch (e) {
      RegistroApp.error('Error al obtener empresa_config', tag: 'CONFIG', error: e);
      return null;
    }
  }

  /// Actualiza la configuración de empresa (Solo Admin vía RLS)
  static Future<bool> actualizarPerfil(BusinessProfile perfil) async {
    try {
      await _client
          .from('empresa_config')
          .upsert(perfil.toJson());
      return true;
    } catch (e) {
      RegistroApp.error('Error al actualizar empresa_config', tag: 'CONFIG', error: e);
      return false;
    }
  }
}
