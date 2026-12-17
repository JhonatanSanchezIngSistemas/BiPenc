import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/repositorios/remoto/ventas_repository.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Helper para subir catálogo local y ventas pendientes hacia Supabase.
class SyncUploadHelper {
  SyncUploadHelper({
    required SupabaseClient Function() clientProvider,
    required VentasRemotoRepository Function() ventasRepoProvider,
  })  : _clientProvider = clientProvider,
        _ventasRepoProvider = ventasRepoProvider;

  final SupabaseClient Function() _clientProvider;
  final VentasRemotoRepository Function() _ventasRepoProvider;

  SupabaseClient get _client => _clientProvider();

  Future<int> subirCatalogoLocal() async {
    try {
      final productos = await RepositorioProductosLocal.obtenerTodosLosProductos();
      if (productos.isEmpty) return 0;

      RegistroApp.info(
        'Subiendo catálogo local: ${productos.length} productos',
        tag: 'SYNC',
      );
      int subidos = 0;
      for (final p in productos) {
        try {
          await _client.from('productos').upsert({
            'sku': p.skuCode,
            'nombre': p.nombre,
            'marca': p.marca,
            'categoria': p.categoria,
            'precio_propuesto': p.precioPropuesto,
            'estado': p.estado,
            'imagen_url': p.imagenPath,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }, onConflict: 'sku');

          if (p.presentaciones.isNotEmpty) {
            final presentationsBatch = p.presentaciones
                .map((pres) => {
                      'sku_code': pres.barcode ?? pres.id,
                      'product_id': null,
                      'price': pres.getPriceByType('NORMAL'),
                      'conversion_factor': pres.conversionFactor,
                      'is_active': true,
                    })
                .toList();
            await _client
                .from('product_presentations')
                .upsert(presentationsBatch, onConflict: 'sku_code');
          }
          subidos++;
        } catch (e) {
          RegistroApp.error('Error subiendo producto ${p.skuCode}: $e', tag: 'SYNC');
        }
      }
      return subidos;
    } catch (e) {
      RegistroApp.error('Error general en subirCatalogoLocal', tag: 'SYNC', error: e);
      return 0;
    }
  }

  Future<void> subirVentasPendientes() async {
    try {
      final pendientes = await ServicioDbLocal.obtenerVentasPendientes();
      if (pendientes.isEmpty) return;

      RegistroApp.info('Subiendo ${pendientes.length} ventas pendientes', tag: 'SYNC');
      for (final raw in pendientes) {
        final idRaw = raw['id'];
        final idLocal = idRaw is int ? idRaw : int.tryParse(idRaw?.toString() ?? '');
        try {
          final venta = Venta.fromDbLocal(raw);
          final (success, errorMsg) =
              await _ventasRepoProvider().insertarVentaWaterfall(venta);
          if (success) {
            if (idLocal != null) {
              await ServicioDbLocal.marcarVentaSincronizada(idLocal);
            }
          } else if (idLocal != null) {
            await ServicioDbLocal.registrarErrorSincronizacion(
              idLocal,
              errorMsg ?? 'Fallo al sincronizar venta con Supabase',
            );
          }
        } catch (e) {
          if (idLocal != null) {
            await ServicioDbLocal.registrarErrorSincronizacion(idLocal, e.toString());
          }
          RegistroApp.error(
            'Error subiendo venta pendiente ${idLocal ?? 'desconocido'}',
            tag: 'SYNC',
            error: e,
          );
        }
      }
    } catch (e) {
      RegistroApp.error('Error en subirVentasPendientes', tag: 'SYNC', error: e);
    }
  }
}
