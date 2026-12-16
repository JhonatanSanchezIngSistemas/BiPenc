import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utilidades/registro_app.dart';

/// Registra cada dispositivo físico que ejecuta BiPenc en `public.dispositivos_bipenc`.
class ServicioDispositivos {
  ServicioDispositivos._();

  static Future<void> registrarDispositivoActual() async {
    if (kIsWeb) return;
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      var deviceKey = prefs.getString('bipenc_device_key') ?? '';
      if (deviceKey.isEmpty) {
        deviceKey =
            '${Platform.operatingSystem}-${DateTime.now().millisecondsSinceEpoch}';
        await prefs.setString('bipenc_device_key', deviceKey);
      }

      final info = await PackageInfo.fromPlatform();
      final appVer = '${info.version}+${info.buildNumber}';

      await client.rpc('registrar_dispositivo_bipenc', params: {
        'p_device_key': deviceKey,
        'p_modelo': Platform.localHostname,
        'p_fabricante': Platform.operatingSystem,
        'p_android_version': Platform.operatingSystemVersion,
        'p_app_version': appVer,
      });
    } catch (e) {
      RegistroApp.warn('No se pudo registrar dispositivo: $e', tag: 'DEVICE');
    }
  }
}
