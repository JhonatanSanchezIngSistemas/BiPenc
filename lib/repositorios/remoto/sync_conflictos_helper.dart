import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/repositorios/remoto/ventas_repository.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Helper para resolución de conflictos Last-Timestamp-Wins y drenaje de colas sync.
class SyncConflictosHelper {
  SyncConflictosHelper({
    required SupabaseClient Function() clientProvider,
    required VentasRemotoRepository Function() ventasRepoProvider,
  })  : _clientProvider = clientProvider,
        _ventasRepoProvider = ventasRepoProvider;

  final SupabaseClient Function() _clientProvider;
  final VentasRemotoRepository Function() _ventasRepoProvider;

  SupabaseClient get _client => _clientProvider();

  /// Resuelve conflictos locales vs nube con estrategia Last-Timestamp-Wins.
  Future<void> resolverConflictosSync() async {
    try {
      final localesModificados =
          await ServicioDbLocal.obtenerProductosModificadosLocalmente();
      if (localesModificados.isEmpty) return;

      RegistroApp.info(
        'Resolviendo conflictos para ${localesModificados.length} productos...',
        tag: 'SYNC_T1_2',
      );

      for (final local in localesModificados) {
        try {
          final cloudRow = await _client
              .from('productos')
              .select('last_sync_timestamp, local_version')
              .eq('id', local.id)
              .maybeSingle();
          if (cloudRow == null) continue;

          final rawCloudTs = cloudRow['last_sync_timestamp']?.toString();
          final cloudTs =
              (rawCloudTs != null ? DateTime.tryParse(rawCloudTs) : null) ??
                  DateTime.fromMillisecondsSinceEpoch(0);
          final localTs =
              local.lastSyncTimestamp ?? DateTime.fromMillisecondsSinceEpoch(0);

          if (localTs.isAfter(cloudTs)) {
            RegistroApp.info('Conflicto ${local.skuCode}: Local gana (Pushing)', tag: 'SYNC_T1_2');
            await _client.from('productos').update({
              'last_sync_timestamp': localTs.toIso8601String(),
              'local_version': 0,
              'nombre': local.nombre,
              'marca': local.marca,
              'categoria': local.categoria,
              'precio_base': local.precioBase,
              'precio_mayorista': local.precioMayorista,
              'piso_almacen': local.pisoAlmacen,
              'caja_contenedor': local.cajaContenedor,
              'campana_temporada': local.campanaTemporada,
              'stock_actual': local.stockActual,
              'presentaciones':
                  local.presentaciones.map((p) => p.toJson()).toList(),
            }).eq('sku', local.skuCode);

            await _registrarConflicto(
              local.id,
              local.localVersion,
              cloudRow['local_version'],
              local.skuCode,
              'LocalWins',
            );
          } else {
            RegistroApp.info(
              'Conflicto ${local.skuCode}: Nube gana (Skipping local change)',
              tag: 'SYNC_T1_2',
            );
            await _registrarConflicto(
              local.id,
              local.localVersion,
              cloudRow['local_version'],
              local.skuCode,
              'ServerWins',
            );
          }
        } catch (itemError) {
          RegistroApp.error(
            'Error resolviendo conflicto para ${local.skuCode}: $itemError',
            tag: 'SYNC_T1_2',
          );
        }
      }
    } catch (e) {
      RegistroApp.error('Error general en resolverConflictosSync: $e', tag: 'SYNC_T1_2');
    }
  }

  Future<void> _registrarConflicto(
    String entidadId,
    int versionLocal,
    dynamic versionServidor,
    String skuCode,
    String motivo,
  ) async {
    await _client.from('sync_conflicts').insert({
      'entidad': 'productos',
      'entidad_id': entidadId,
      'payload': {
        'version_local': versionLocal,
        'version_servidor': versionServidor,
        'sku_code': skuCode,
      },
      'motivo': motivo,
    });
  }

  /// Procesa la cola legacy `sync_queue`.
  Future<void> procesarSyncQueue() async {
    try {
      final eventos = await ServicioDbLocal.obtenerSyncQueue();
      if (eventos.isEmpty) return;

      for (final evento in eventos) {
        try {
          final id = (evento['id'] as num?)?.toInt();
          final tipo = (evento['tipo'] ?? evento['operacion'])?.toString() ?? '';
          final dataRaw = evento['data'] ?? evento['datos'];
          final data = dataRaw is String
              ? (jsonDecode(dataRaw) as Map<String, dynamic>)
              : (dataRaw as Map<String, dynamic>? ?? {});
          if (tipo == 'PRODUCTO_UPSERT') {
            await _client.from('productos').upsert(data);
          }
          if (id != null) {
            await ServicioDbLocal.eliminarDeSyncQueue(id);
          }
        } catch (e) {
          RegistroApp.warn(
            'Error procesando sync_queue item ${evento['id'] ?? 'desconocido'}',
            tag: 'SYNC',
            error: e,
          );
        }
      }
    } catch (e) {
      RegistroApp.error('Error general procesando sync_queue', tag: 'SYNC', error: e);
    }
  }

  /// Procesa la cola `sync_queue_v2` con reintentos registrados localmente.
  Future<void> procesarSyncQueueV2() async {
    try {
      final eventos = await ServicioDbLocal.obtenerSyncQueueV2Pendiente();
      if (eventos.isEmpty) return;

      for (final evento in eventos) {
        final id = evento['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final tabla = (evento['tabla'] ?? '').toString();
        final operacion = (evento['operacion'] ?? 'UPSERT').toString().toUpperCase();
        final datosRaw = evento['datos'];
        final data = datosRaw is String
            ? (jsonDecode(datosRaw) as Map<String, dynamic>)
            : (datosRaw as Map<String, dynamic>? ?? {});

        try {
          await _ejecutarOperacionV2(tabla: tabla, operacion: operacion, data: data);
          await ServicioDbLocal.marcarSyncQueueV2Sincronizado(id);
        } catch (e) {
          await ServicioDbLocal.registrarIntentoSyncQueueV2(id, e.toString());
          RegistroApp.warn('Error procesando sync_queue_v2 item $id', tag: 'SYNC', error: e);
        }
      }
    } catch (e) {
      RegistroApp.error('Error general procesando sync_queue_v2', tag: 'SYNC', error: e);
    }
  }

  Future<void> _ejecutarOperacionV2({
    required String tabla,
    required String operacion,
    required Map<String, dynamic> data,
  }) async {
    if (operacion == 'VINCULAR_CODIGO') {
      await _client.from('producto_codigos').upsert({
        'codigo_barras': data['codigo_barras'],
        'producto_sku': data['producto_id'] ?? data['producto_sku'],
        'descripcion_variante': data['descripcion_variante'],
      }, onConflict: 'codigo_barras,producto_sku');
    } else if (operacion == 'DESVINCULAR_CODIGO') {
      await _client
          .from('producto_codigos')
          .delete()
          .eq('codigo_barras', data['codigo_barras'])
          .eq('producto_sku', data['producto_id'] ?? data['producto_sku']);
    } else if (operacion == 'ANULAR') {
      final correlativo = data['correlativo']?.toString();
      if (correlativo != null && correlativo.isNotEmpty) {
        await _ventasRepoProvider().anularVentaEnNube(
          correlativo: correlativo,
          motivo: data['anulado_motivo']?.toString() ?? 'ANULADO',
          aliasUsuario: data['anulado_por']?.toString() ?? 'SISTEMA',
        );
      }
    } else if (operacion == 'DELETE' && tabla.isNotEmpty) {
      final idRow = data['id']?.toString();
      final skuRow = data['sku']?.toString();
      final query = _client.from(tabla).delete();
      if (idRow != null && idRow.isNotEmpty) {
        await query.eq('id', idRow);
      } else if (skuRow != null && skuRow.isNotEmpty) {
        await query.eq('sku', skuRow);
      }
    } else if (operacion == 'SALE_EVENT') {
      RegistroApp.debug('SALE_EVENT sync omitido', tag: 'SYNC');
    } else if (operacion == 'INSERT' && tabla.isNotEmpty) {
      await _client.from(tabla).insert(data);
    } else if (tabla.isNotEmpty) {
      await _client.from(tabla).upsert(data);
    }
  }
}
