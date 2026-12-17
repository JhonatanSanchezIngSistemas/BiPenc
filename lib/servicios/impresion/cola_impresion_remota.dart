import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../servicio_impresion.dart';
import '../servicio_sesion.dart';
import '../../utilidades/registro_app.dart';

/// Malla híbrida Internet + Bluetooth para impresión compartida (`public.print_queue`).
/// Permite que cualquier celular fuera de alcance envíe tickets a Supabase para que
/// otro celular cercano a la ticketera POS E802B los imprima automáticamente.
class ColaImpresionRemota {
  ColaImpresionRemota._();
  static bool _procesando = false;

  static SupabaseClient get _client => Supabase.instance.client;

  static String get _nombreDispositivo =>
      kIsWeb ? 'Web' : (Platform.isAndroid ? 'Android' : 'Dispositivo');

  /// Publica un ticket en `public.print_queue` para que cualquier celular cercano lo imprima.
  static Future<bool> publicarTrabajo({
    required List<int> bytes,
    required String tipoComprobante,
    required String ventaId,
  }) async {
    if (_client.auth.currentUser == null) return false;
    try {
      final alias = ServicioSesion().perfil?.alias ?? 'STAFF';
      await _client.from('print_queue').insert({
        'correlativo': ventaId.isNotEmpty ? ventaId : tipoComprobante,
        'estado': 'PENDIENTE',
        'emisor_alias': alias,
        'emisor_dispositivo': _nombreDispositivo,
        'payload': {
          'bytes_b64': base64Encode(bytes),
          'tipo': tipoComprobante,
          'venta_id': ventaId,
        },
      });
      RegistroApp.info(
        'Ticket publicado en malla remota: $ventaId ($tipoComprobante)',
        tag: 'PRINT_MESH',
      );
      return true;
    } catch (e) {
      RegistroApp.warn('No se pudo publicar en print_queue: $e',
          tag: 'PRINT_MESH');
      return false;
    }
  }

  /// Revisa si hay tickets remotos pendientes y los imprime si este celular alcanza la POS E802B.
  static Future<void> procesarSiguienteRemoto() async {
    if (_procesando || kIsWeb || !Platform.isAndroid) return;
    if (_client.auth.currentUser == null) return;
    _procesando = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final mac = prefs.getString('printer_mac') ?? '';
      if (mac.isEmpty) return;

      final pendientes = await _client
          .from('print_queue')
          .select('id')
          .eq('estado', 'PENDIENTE')
          .limit(1);
      if ((pendientes as List).isEmpty) return;

      await ServicioImpresion().intentarReconectar();
      final conectado = await PrintBluetoothThermal.connectionStatus;
      if (!conectado) return;

      final alias = ServicioSesion().perfil?.alias ?? 'CAJA';
      final job = await _client.rpc('tomar_siguiente_impresion_remota', params: {
        'p_receptor': '$alias ($_nombreDispositivo)',
      });
      if (job == null || job is! Map) return;

      final jobId = job['id']?.toString() ?? '';
      final payload = job['payload'] as Map? ?? {};
      final b64 = payload['bytes_b64']?.toString() ?? '';
      if (jobId.isEmpty || b64.isEmpty) return;

      final List<int> bytes = List<int>.from(base64Decode(b64));
      final ok = await _escribirEnBloques(bytes);
      await _liberarBluetooth();

      await _client.rpc('marcar_impresion_remota', params: {
        'p_id': jobId,
        'p_estado': ok ? 'COMPLETADO' : 'PENDIENTE',
      });
      RegistroApp.info('Impresión remota $jobId -> ok=$ok', tag: 'PRINT_MESH');
    } catch (e) {
      RegistroApp.warn('Error en malla de impresión remota: $e',
          tag: 'PRINT_MESH');
    } finally {
      _procesando = false;
    }
  }

  /// Envía los bytes en bloques de 160 B con pausa de 45 ms para evitar
  /// desbordamiento del buffer SPP al imprimir logo y QR en la POS E802B.
  static Future<bool> _escribirEnBloques(List<int> bytes) async {
    const chunkSize = 160;
    for (var i = 0; i < bytes.length; i += chunkSize) {
      final end = (i + chunkSize < bytes.length) ? i + chunkSize : bytes.length;
      final ok = await PrintBluetoothThermal.writeBytes(bytes.sublist(i, end))
          .timeout(const Duration(seconds: 6), onTimeout: () => false);
      if (!ok) return false;
      if (end < bytes.length) {
        await Future<void>.delayed(const Duration(milliseconds: 45));
      }
    }
    return true;
  }

  /// Libera la conexión Bluetooth tras imprimir para no bloquear a otros celulares.
  static Future<void> _liberarBluetooth() async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (e, st) {
      RegistroApp.warn(
        'Error liberando conexión Bluetooth tras impresión remota',
        tag: 'PRINT_MESH',
        error: e,
        stackTrace: st,
      );
    }
  }
}
