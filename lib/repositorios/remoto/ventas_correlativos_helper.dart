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
          .select('id, tipo_documento, serie, ultimo_numero');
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
