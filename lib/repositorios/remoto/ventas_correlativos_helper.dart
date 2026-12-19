import 'dart:async';
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Helper para correlativos remotos, fallback offline y reset de ventas.
class VentasCorrelativosHelper {
  VentasCorrelativosHelper({
    required SupabaseClient Function() clientProvider,
    required SupabaseClient? Function() maybeClientProvider,
  })  : _clientProvider = clientProvider,
        _maybeClientProvider = maybeClientProvider;

  final SupabaseClient Function() _clientProvider;
  final SupabaseClient? Function() _maybeClientProvider;

  SupabaseClient get _client => _clientProvider();

  Future<String> generarSiguienteCorrelativo(String alias) async {
    try {
      RegistroApp.debug(
        'Llamando RPC generar_correlativo para alias: $alias',
        tag: 'CORRELATIVO',
      );
      final res = await _client
          .rpc('generar_correlativo', params: {'alias': alias})
          .maybeSingle();
      if (res != null && res['correlativo'] != null) {
        final corrResult = res['correlativo'].toString();
        RegistroApp.info('Correlativo generado por RPC: $corrResult', tag: 'CORRELATIVO');
        return corrResult;
      }
      throw Exception('RPC retornó respuesta vacía');
    } on PostgrestException catch (e) {
      RegistroApp.warning(
        'Error PostgreSQL en RPC de correlativo: ${e.message}',
        tag: 'CORRELATIVO',
      );
      return generarCorrelativoFallback(alias: alias, motivo: e.message);
    } on TimeoutException {
      RegistroApp.warning('Timeout en RPC correlativo.', tag: 'CORRELATIVO');
      return generarCorrelativoFallback(alias: alias, motivo: 'timeout');
    } catch (e) {
      RegistroApp.error(
        'Error inesperado en RPC correlativo: $e',
        tag: 'CORRELATIVO',
        error: e,
      );
      return generarCorrelativoFallback(alias: alias, motivo: e.toString());
    }
  }

  String generarCorrelativoFallback({String? alias, String? motivo}) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rand = Random().nextInt(9000) + 1000;
    final device = _maybeClientProvider()?.auth.currentUser?.id ?? 'device';
    final corr = 'T-${alias ?? 'POS'}-$device-$ts-$rand';
    RegistroApp.warning(
      'Fallback de correlativo usado: $corr (motivo: ${motivo ?? 'desconocido'})',
      tag: 'CORRELATIVO',
    );
    return corr;
  }

  Future<List<Map<String, dynamic>>> obtenerConfigCorrelativos() async {
    try {
      final res = await _client
          .from('config_correlativos')
          .select('id, tipo_documento, serie, ultimo_numero')
          .limit(50);
      return (res as List).cast<Map<String, dynamic>>();
    } catch (e) {
      RegistroApp.error('Error obteniendo config_correlativos', tag: 'CORR', error: e);
      return [];
    }
  }

  Future<void> upsertConfigCorrelativo({
    required String tipoDocumento,
    required String serie,
    required int ultimoNumero,
  }) async {
    try {
      final payload = {
        'tipo_documento': tipoDocumento,
        'serie': serie,
        'ultimo_numero': ultimoNumero,
      };
      try {
        await _client
            .from('config_correlativos')
            .upsert(payload, onConflict: 'tipo_documento,serie');
      } on PostgrestException catch (e) {
        RegistroApp.warn(
          'Upsert correlativo con conflict compuesto falló, reintentando simple',
          tag: 'CORR',
          error: e,
        );
        await _client
            .from('config_correlativos')
            .upsert(payload, onConflict: 'tipo_documento');
      }
    } catch (e) {
      RegistroApp.error('Error upsert correlativo', tag: 'CORR', error: e);
    }
  }

  /// Extrae el número entero de un [correlativo] perteneciente a [serie].
  /// Ejemplo: serie `'F001'`, correlativo `'F001-00007'` -> `7`.
  /// Retorna `0` si el correlativo no corresponde a la serie o no es numérico.
  static int extraerNumeroCorrelativo(String serie, String? correlativo) {
    if (correlativo == null) return 0;
    final serieNorm = serie.trim().toUpperCase();
    final corrNorm = correlativo.trim().toUpperCase();
    if (serieNorm.isEmpty || !corrNorm.startsWith('$serieNorm-')) return 0;
    final sufijo = corrNorm.substring(serieNorm.length + 1).trim();
    if (sufijo.isEmpty || !RegExp(r'^\d+$').hasMatch(sufijo)) return 0;
    return int.tryParse(sufijo) ?? 0;
  }

  /// Reserva de forma atómica el siguiente correlativo en Supabase para [serie]
  /// mediante la RPC `generar_siguiente_correlativo` con timeout de 4s.
  /// Retorna `null` si no hay sesión/conexión o si falla la llamada remota.
  Future<String?> reservarCorrelativoPorSerie(
    String serie, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final serieNorm = serie.trim().toUpperCase();
    if (serieNorm.isEmpty) return null;
    final client = _maybeClientProvider();
    if (client == null || client.auth.currentSession == null) {
      RegistroApp.warn(
        'Reserva remota de correlativo omitida ($serieNorm): sin sesión activa',
        tag: 'CORRELATIVO',
      );
      return null;
    }
    try {
      final res = await client
          .rpc('generar_siguiente_correlativo', params: {'p_scope': serieNorm})
          .timeout(timeout);
      final num = _parseCorrelativoNumero(res);
      if (num == null || num <= 0) {
        RegistroApp.warn(
          'RPC generar_siguiente_correlativo retornó valor inválido ($res) para $serieNorm',
          tag: 'CORRELATIVO',
        );
        return null;
      }
      return '$serieNorm-${num.toString().padLeft(5, '0')}';
    } catch (e) {
      RegistroApp.warn(
        'No se pudo reservar correlativo remoto para $serieNorm; se usará flujo local',
        tag: 'CORRELATIVO',
        error: e,
      );
      return null;
    }
  }

  static int? _parseCorrelativoNumero(dynamic res) {
    if (res is int) return res;
    if (res is num) return res.toInt();
    if (res is String) return int.tryParse(res.trim());
    return null;
  }

  /// Consulta en Supabase el mayor correlativo registrado para [serie] en
  /// `public.ventas` y `config_correlativos`.
  /// Usa [timeout] corto (4s por defecto) y retorna `0` de forma segura offline.
  Future<int> obtenerUltimoNumeroSerieRemoto(
    String serie, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final serieNorm = serie.trim().toUpperCase();
    if (serieNorm.isEmpty) return 0;
    final client = _maybeClientProvider();
    if (client == null) return 0;

    final resultados = await Future.wait<int>([
      _maxCorrelativoDesdeVentas(client, serieNorm, timeout),
      _maxCorrelativoDesdeConfig(client, serieNorm, timeout),
    ]);
    return max(resultados[0], resultados[1]);
  }

  Future<int> _maxCorrelativoDesdeVentas(
    SupabaseClient client,
    String serieNorm,
    Duration timeout,
  ) async {
    try {
      final res = await client
          .from('ventas')
          .select('correlativo')
          .ilike('correlativo', '$serieNorm-%')
          .order('correlativo', ascending: false)
          .limit(200)
          .timeout(timeout);
      var maxNum = 0;
      for (final row in (res as List).cast<Map<String, dynamic>>()) {
        final num = extraerNumeroCorrelativo(
          serieNorm,
          row['correlativo']?.toString(),
        );
        if (num > maxNum) maxNum = num;
      }
      return maxNum;
    } on TimeoutException {
      RegistroApp.warning(
        'Timeout consultando correlativo remoto en ventas ($serieNorm)',
        tag: 'CORRELATIVO',
      );
      return 0;
    } catch (e) {
      RegistroApp.warning(
        'No se pudo consultar correlativo remoto en ventas ($serieNorm): $e',
        tag: 'CORRELATIVO',
      );
      return 0;
    }
  }

  Future<int> _maxCorrelativoDesdeConfig(
    SupabaseClient client,
    String serieNorm,
    Duration timeout,
  ) async {
    try {
      final res = await client
          .from('config_correlativos')
          .select('ultimo_numero')
          .ilike('serie', serieNorm)
          .limit(5)
          .timeout(timeout);
      var maxNum = 0;
      for (final row in (res as List).cast<Map<String, dynamic>>()) {
        final raw = row['ultimo_numero'];
        final num = raw is int ? raw : int.tryParse(raw?.toString() ?? '') ?? 0;
        if (num > maxNum) maxNum = num;
      }
      return maxNum;
    } catch (e) {
      RegistroApp.debug(
        'Consulta opcional config_correlativos omitida ($serieNorm): $e',
        tag: 'CORRELATIVO',
      );
      return 0;
    }
  }

  Future<bool> resetVentasProduccion() async {
    try {
      await _client.rpc('reset_ventas');
      return true;
    } catch (e) {
      RegistroApp.error('Error ejecutando reset_ventas', tag: 'RESET', error: e);
      return false;
    }
  }
}
