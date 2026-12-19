import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/base/constantes/categorias_producto.dart';
import 'package:bipenc/base/constantes/estados_producto.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Helper para operaciones CRUD de categorías en Supabase.
class CategoriasRemotoHelper {
  CategoriasRemotoHelper(this._clientProvider);

  final SupabaseClient Function() _clientProvider;

  SupabaseClient get _client => _clientProvider();

  Future<List<String>> obtenerCategorias() async {
    try {
      final res = await _client
          .from('categorias')
          .select('nombre')
          .order('nombre')
          .limit(200);
      return (res as List).map((row) => row['nombre'].toString()).toList();
    } catch (e) {
      RegistroApp.warning(
        'No se pudo obtener categorías de Supabase. Usando locales.',
        tag: 'SYNC',
      );
      return List.from(CategoriasProducto.lista);
    }
  }

  Future<void> agregarCategoria(String nombre) async {
    try {
      await _client
          .from('categorias')
          .upsert({'nombre': nombre}, onConflict: 'nombre');
      RegistroApp.info('Categoría agregada/actualizada: $nombre', tag: 'SYNC');
    } catch (e) {
      RegistroApp.error('Error agregando categoría a Supabase', tag: 'SYNC', error: e);
    }
  }

  Future<bool> eliminarCategoriaSiNoEstaEnUso(String nombre) async {
    try {
      const categoriaFallback = 'SIN CATEGORIA';
      final inUse = await _client
          .from('productos')
          .select('id')
          .eq('categoria', nombre)
          .eq('estado', EstadoProducto.activo)
          .limit(1);

      if ((inUse as List).isNotEmpty) {
        await _client.from('categorias').upsert({'nombre': categoriaFallback});
        await _client
            .from('productos')
            .update({'categoria': categoriaFallback})
            .eq('categoria', nombre);
        RegistroApp.warning(
          'Productos reasignados a "$categoriaFallback" porque la categoría "$nombre" estaba en uso',
          tag: 'SYNC',
        );
      }

      await _client.from('categorias').delete().eq('nombre', nombre);
      RegistroApp.info('Categoría eliminada: $nombre', tag: 'SYNC');
      return true;
    } catch (e) {
      RegistroApp.error('Error eliminando categoría en Supabase', tag: 'SYNC', error: e);
      return false;
    }
  }
}
