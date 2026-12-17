import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/repositorios/remoto/producto_remoto_mapper.dart';
import 'package:bipenc/repositorios/remoto/sync_conflictos_helper.dart';
import 'package:bipenc/repositorios/remoto/sync_upload_helper.dart';
import 'package:bipenc/repositorios/remoto/ventas_payload_mapper.dart';
import 'package:bipenc/repositorios/remoto/ventas_repository.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/supabase/servicio_monitoreo.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Contrato remoto para sincronización bidireccional de catálogo, ventas y colas.
abstract interface class SyncRemotoRepository {
  Future<bool> sincronizarProductos();
  Future<void> resolverConflictosSync();
  Future<int> subirCatalogoLocal();
  Future<void> subirVentasPendientes();
  Future<void> procesarSyncQueue();
  Future<void> procesarSyncQueueV2();
  Future<(bool ok, String error)> syncAll({
    bool soloProductos = false,
    bool soloVentas = false,
  });
  Future<void> sincronizarDepositos();
  Future<void> sincronizarStockMultiDeposito();
  @Deprecated('Usa ServicioMonitoreoSupabase.upsertCarritoEnVivo')
  Future<void> upsertCarritoEnVivo(Map<String, dynamic> payload);
}

/// Implementación Supabase de [SyncRemotoRepository].
class SupabaseSyncRepository implements SyncRemotoRepository {
  SupabaseSyncRepository({
    SupabaseClient? client,
    SupabaseClient Function()? clientProvider,
    VentasRemotoRepository Function()? ventasRepoProvider,
  })  : _clientProvider =
            clientProvider ??
            (client != null ? () => client : () => Supabase.instance.client),
        _ventasRepoProvider =
            ventasRepoProvider ??
            (() => SupabaseVentasRepository(
                  clientProvider: clientProvider ??
                      (client != null
                          ? () => client
                          : () => Supabase.instance.client),
                ));

  static const String _lastFullSyncKey = 'productos_last_full_sync_ms';
  static const String _lastDeltaSyncKey = 'productos_last_delta_sync_ms';
  static const Duration _fullSyncInterval = Duration(hours: 24);
  static const int _pageSize = 500;

  final SupabaseClient Function() _clientProvider;
  final VentasRemotoRepository Function() _ventasRepoProvider;

  late final SyncConflictosHelper _conflictosHelper = SyncConflictosHelper(
    clientProvider: _clientProvider,
    ventasRepoProvider: _ventasRepoProvider,
  );
  late final SyncUploadHelper _uploadHelper = SyncUploadHelper(
    clientProvider: _clientProvider,
    ventasRepoProvider: _ventasRepoProvider,
  );

  SupabaseClient get _client => _clientProvider();

  @override
  Future<bool> sincronizarProductos() async {
    try {
      await resolverConflictosSync();

      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().toUtc();
      final lastFullMs = prefs.getInt(_lastFullSyncKey);
      final lastDeltaMs = prefs.getInt(_lastDeltaSyncKey);
      final lastFull = lastFullMs != null
          ? DateTime.fromMillisecondsSinceEpoch(lastFullMs, isUtc: true)
          : null;
      final doFull =
          lastFull == null || now.difference(lastFull) >= _fullSyncInterval;

      if (doFull) {
        final ok = await _fullSyncProductos();
        if (ok) {
          await prefs.setInt(_lastFullSyncKey, now.millisecondsSinceEpoch);
          await prefs.setInt(_lastDeltaSyncKey, now.millisecondsSinceEpoch);
        }
        return ok;
      }

      final since = lastDeltaMs != null
          ? DateTime.fromMillisecondsSinceEpoch(lastDeltaMs, isUtc: true)
          : lastFull;

      try {
        final result = await _deltaSyncProductos(since);
        if (result.ok) {
          final marker = (result.maxUpdated ?? now).toUtc();
          await prefs.setInt(_lastDeltaSyncKey, marker.millisecondsSinceEpoch);
        }
        return result.ok;
      } on PostgrestException catch (e) {
        if (VentasPayloadMapper.isMissingColumnError(e, 'updated_at')) {
          RegistroApp.warning(
            'sincronizarProductos: updated_at no disponible, fallback full sync',
            tag: 'SYNC',
          );
          final ok = await _fullSyncProductos();
          if (ok) {
            await prefs.setInt(_lastFullSyncKey, now.millisecondsSinceEpoch);
            await prefs.setInt(_lastDeltaSyncKey, now.millisecondsSinceEpoch);
          }
          return ok;
        }
        rethrow;
      }
    } catch (e) {
      RegistroApp.error('Error sincronizando productos: $e', tag: 'SYNC', error: e);
      return false;
    }
  }

  Future<bool> _fullSyncProductos() async {
    final List<Producto> productos = [];
    var offset = 0;

    while (true) {
      final response = await _client
          .from('productos')
          .select(kProductosSelectCols)
          .order('id', ascending: true)
          .range(offset, offset + _pageSize - 1);
      final lista = response as List;
      if (lista.isEmpty) break;
      productos.addAll(
        lista
            .map<Producto>((row) => mapRowToProducto(row as Map<String, dynamic>))
            .where((p) => p.id.isNotEmpty),
      );
      if (lista.length < _pageSize) break;
      offset += _pageSize;
    }

    if (productos.isEmpty) {
      RegistroApp.info(
        'sincronizarProductos: tabla "productos" sin filas (catálogo vacío)',
        tag: 'SYNC',
      );
      return true;
    }

    try {
      await ServicioDbLocal.upsertProductos(productos);
      final cloudIds = productos.map((p) => p.id).toSet();
      final localCount = await ServicioDbLocal.contarProductos();
      if (localCount > 0) {
        final localProducts = await ServicioDbLocal.buscarLocal('');
        final localIds = localProducts.map((p) => p.id).toSet();
        for (final deletedId in localIds.difference(cloudIds)) {
          await ServicioDbLocal.eliminarProductoLocal(deletedId);
        }
      }
    } catch (dbError) {
      RegistroApp.error(
        'Fallo crítico insertando productos en SQLite local',
        tag: 'SYNC',
        error: dbError,
      );
      return false;
    }
    return true;
  }

  Future<({bool ok, DateTime? maxUpdated, int fetched})> _deltaSyncProductos(
    DateTime since,
  ) async {
    DateTime? maxUpdated;
    var totalFetched = 0;
    var offset = 0;
    final sinceIso = since.toUtc().toIso8601String();

    while (true) {
      final data = await _client
          .from('productos')
          .select(kProductosSelectCols)
          .gt('updated_at', sinceIso)
          .order('updated_at', ascending: true)
          .range(offset, offset + _pageSize - 1)
          .timeout(const Duration(seconds: 30));

      final lista = data as List;
      if (lista.isEmpty) break;
      totalFetched += lista.length;

      final productos = lista
          .map<Producto>((row) => mapRowToProducto(row as Map<String, dynamic>))
          .where((p) => p.id.isNotEmpty)
          .toList();

      await ServicioDbLocal.upsertProductos(productos);

      for (final row in lista) {
        final raw = (row as Map<String, dynamic>)['updated_at'];
        final parsed = raw != null ? DateTime.tryParse(raw.toString()) : null;
        final currentMax = maxUpdated;
        if (parsed != null &&
            (currentMax == null || parsed.isAfter(currentMax))) {
          maxUpdated = parsed;
        }
      }

      if (lista.length < _pageSize) break;
      offset += _pageSize;
    }

    return (ok: true, maxUpdated: maxUpdated, fetched: totalFetched);
  }

  @override
  Future<void> resolverConflictosSync() =>
      _conflictosHelper.resolverConflictosSync();

  @override
  Future<int> subirCatalogoLocal() => _uploadHelper.subirCatalogoLocal();

  @override
  Future<void> subirVentasPendientes() => _uploadHelper.subirVentasPendientes();

  @override
  Future<void> procesarSyncQueue() => _conflictosHelper.procesarSyncQueue();

  @override
  Future<void> procesarSyncQueueV2() => _conflictosHelper.procesarSyncQueueV2();

  @override
  Future<(bool ok, String error)> syncAll({
    bool soloProductos = false,
    bool soloVentas = false,
  }) async {
    try {
      if (!soloVentas) {
        final ok = await sincronizarProductos();
        if (!ok) return (false, 'sync productos falló');
      }
      if (!soloProductos) {
        await subirVentasPendientes();
      }
      await procesarSyncQueueV2();
      return (true, '');
    } catch (e, st) {
      RegistroApp.warn('syncAll falló', tag: 'SYNC', error: e, stackTrace: st);
      return (false, e.toString());
    }
  }

  @override
  Future<void> sincronizarDepositos() async {
    RegistroApp.debug('sincronizarDepositos: no-op (sin cache local)', tag: 'SYNC');
  }

  @override
  Future<void> sincronizarStockMultiDeposito() async {
    RegistroApp.debug('sincronizarStockMultiDeposito: no-op (pendiente)', tag: 'SYNC');
  }

  @override
  @Deprecated('Usa ServicioMonitoreoSupabase.upsertCarritoEnVivo')
  Future<void> upsertCarritoEnVivo(Map<String, dynamic> payload) async {
    await ServicioMonitoreoSupabase.upsertCarritoEnVivo(payload);
  }
}
