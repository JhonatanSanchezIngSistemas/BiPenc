import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';

void main() {
  group('Pedido Web y TTL de 2 horas', () {
    test('Deserialización correcta de pedido web desde JSON de Supabase', () {
      final json = {
        'id': 'a81bc81b-dead-beef-cafe-0123456789ab',
        'cliente_nombre': 'Rosa María Quispe',
        'cliente_telefono': '987654321',
        'monto_adelantado': 0.0,
        'total_estimado': 120.0,
        'fecha_recojo': DateTime.now().toIso8601String(),
        'estado': 'PENDIENTE',
        'fotos_urls': <String>[],
        'items': [
          {
            'nombre': 'Vestido Casual Floral Talla M',
            'cantidad': 2,
            'precio_unitario': 60.0,
            'subtotal': 120.0,
          }
        ],
        'notas': '[MODALIDAD: RECOJO_TIENDA] - Contactar antes de venir',
        'created_at': DateTime.now().toIso8601String(),
        'codigo_corto': 'JC-0105',
        'expira_at': DateTime.now().add(const Duration(hours: 2)).toIso8601String(),
        'origen': 'CATALOGO_WEB',
      };

      final pedido = Pedido.fromJson(json);

      expect(pedido.clienteNombre, 'Rosa María Quispe');
      expect(pedido.codigoCorto, 'JC-0105');
      expect(pedido.codigoDisplay, '#JC-0105');
      expect(pedido.origen, 'CATALOGO_WEB');
      expect(pedido.esWeb, isTrue);
      expect(pedido.estaExpirado, isFalse);
      expect(pedido.items.length, 1);
      expect(pedido.items.first['subtotal'], 120.0);
    });

    test('Detección precisa de expiración tras ventana de 2 horas', () {
      final fechaPasada = DateTime.now().subtract(const Duration(minutes: 1));
      final pedidoExpirado = Pedido(
        id: 'ped-exp-01',
        clienteNombre: 'Carlos Paredes',
        montoAdelantado: 0.0,
        totalEstimado: 85.0,
        fechaRecojo: DateTime.now(),
        estado: 'PENDIENTE',
        fotosUrls: const [],
        createdAt: DateTime.now().subtract(const Duration(hours: 2, minutes: 1)),
        codigoCorto: 'JC-0099',
        expiraAt: fechaPasada,
        origen: 'CATALOGO_WEB',
      );

      expect(pedidoExpirado.esWeb, isTrue);
      expect(pedidoExpirado.estaExpirado, isTrue);
      expect(pedidoExpirado.tiempoRestante!.isNegative, isTrue);

      final pedidoCompletado = pedidoExpirado.copyWith(estado: 'ENTREGADO');
      expect(pedidoCompletado.estaExpirado, isFalse);
    });

    test('ProveedorCaja carga items de pedido web directamente al carrito', () {
      final pos = ProveedorCaja(testMode: true);
      final pedido = Pedido(
        id: 'ped-caja-01',
        clienteNombre: 'Ana Lucía Gómez',
        clienteTelefono: '979111222',
        montoAdelantado: 0.0,
        totalEstimado: 140.0,
        fechaRecojo: DateTime.now(),
        estado: 'PENDIENTE',
        fotosUrls: const [],
        createdAt: DateTime.now(),
        codigoCorto: 'JC-0110',
        items: [
          {
            'nombre': 'Blusa Seda Elegante',
            'cantidad': 2,
            'precio_unitario': 45.0,
            'subtotal': 90.0,
          },
          {
            'nombre': 'Pantalón Jean Clásico',
            'cantidad': 1,
            'precio_unitario': 50.0,
            'subtotal': 50.0,
          },
        ],
        origen: 'CATALOGO_WEB',
      );

      pos.cargarDesdePedido(pedido);

      expect(pos.clienteActivo?.nombre, 'Ana Lucía Gómez');
      expect(pos.items.length, 2);
      expect(pos.items[0].producto.nombre, 'Blusa Seda Elegante');
      expect(pos.items[0].cantidad, 2);
      expect(pos.items[0].precioActual, 45.0);
      expect(pos.items[0].subtotal, 90.0);
      expect(pos.items[1].producto.nombre, 'Pantalón Jean Clásico');
      expect(pos.items[1].precioActual, 50.0);
      expect(pos.items[1].subtotal, 50.0);
      expect(pos.totalCobrar, 140.0);
    });
  });
}
