import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/repositorios/remoto/productos_repository.dart';

void main() {
  group('SupabaseProductosRepository búsqueda híbrida', () {
    test('envía filtros RPC y convierte productos y facetas', () async {
      String? functionName;
      Map<String, dynamic>? sentParameters;
      final repository = SupabaseProductosRepository(
        rpcInvoker: (name, parameters) async {
          functionName = name;
          sentParameters = parameters;
          return [
            {
              'productos': [
                {
                  'id': 42,
                  'sku': 'LAP-042',
                  'nombre': 'Lapicero azul',
                  'categoria': 'Escritura',
                  'descripcion': 'Tinta azul',
                  'presentaciones': [],
                  'precio': 2.5,
                  'precio_base': 2.5,
                  'precio_docena': 24.0,
                  'stock_actual': 8,
                  'disponible': true,
                  'ranking': 1000,
                },
              ],
              'facetas_categoria': {'Escritura': 3, 'Cuadernos': 1},
            },
          ];
        },
      );

      final result = await repository.buscarProductosHibrido(
        query: ' lapicero ',
        categoria: ' Escritura ',
        soloStock: true,
        limit: 9,
      );

      expect(functionName, 'buscar_productos_hibrido');
      expect(sentParameters, {
        'p_query': 'lapicero',
        'p_categoria': 'Escritura',
        'p_solo_stock': true,
        'p_limit': 9,
      });
      expect(result.productos, hasLength(1));
      expect(result.productos.single.skuCode, 'LAP-042');
      expect(result.productos.single.nombre, 'Lapicero azul');
      expect(result.productos.single.precioBase, 2.5);
      expect(result.facetasCategoria, {'Escritura': 3, 'Cuadernos': 1});
    });

    test('preserva facetas cuando la categoría filtrada no tiene productos',
        () async {
      final repository = SupabaseProductosRepository(
        rpcInvoker: (_, __) async => [
          {
            'productos': [],
            'facetas_categoria': {'Escritura': 2},
          },
        ],
      );

      final result = await repository.buscarProductosHibrido(
        query: 'lapicero',
        categoria: 'Sin coincidencias',
      );

      expect(result.productos, isEmpty);
      expect(result.facetasCategoria, {'Escritura': 2});
    });

    test('omite el RPC para consultas vacías y valida el límite', () async {
      var rpcCalls = 0;
      final repository = SupabaseProductosRepository(
        rpcInvoker: (_, __) async {
          rpcCalls++;
          return [];
        },
      );

      expect(
        (await repository.buscarProductosHibrido(query: '   ')).productos,
        isEmpty,
      );
      expect(rpcCalls, 0);
      await expectLater(
        repository.buscarProductosHibrido(query: 'lapicero', limit: 101),
        throwsArgumentError,
      );
      expect(rpcCalls, 0);
    });
  });
}
