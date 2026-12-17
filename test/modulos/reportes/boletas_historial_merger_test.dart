import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/modulos/reportes/logica/boletas_historial_merger.dart';

void main() {
  group('BoletasHistorialMerger', () {
    test('muestra ventas remotas en dispositivo sin historial local con ítems decodificables', () {
      final remotos = [
        {
          'id': 'uuid-venta-1',
          'correlativo': 'B001-00010',
          'created_at': '2026-12-17T15:30:00Z',
          'total': 25.50,
          'subtotal': 21.61,
          'igv': 3.89,
          'metodo_pago': 'yape',
          'documento_cliente': '12345678',
          'nombre_cliente': 'JUAN PEREZ',
          'alias_vendedor': 'CAJERO_2',
          'estado_sunat': 'aceptado',
          'sunat_hash': 'HASH-XYZ',
          'sunat_qr_string': '20123456789|03|B001|00010|3.89|25.50|2026-12-17|1|12345678|HASH-XYZ|',
          'anulado': false,
          'despachado': true,
          'venta_items': [
            {
              'producto_id': 42,
              'producto_nombre_snapshot': 'Lapicero Azul',
              'cantidad': 3,
              'precio_unitario': 8.50,
              'subtotal': 25.50,
              'presentacion_id': 'unid',
            },
          ],
        },
      ];

      final res = BoletasHistorialMerger.fusionarHistorial(
        locales: const [],
        remotos: remotos,
      );

      expect(res.ventas, hasLength(1));
      final row = res.ventas.first;
      expect(row['id'], isNull);
      expect(row['correlativo'], 'B001-00010');
      expect(row['sincronizado'], 1);
      expect(row['anulado'], 0);
      expect(row['alias_vendedor'], 'CAJERO_2');
      expect(res.sunatMap['B001-00010']?['estado_sunat'], 'aceptado');
      expect(res.sunatMap['B001-00010']?['sunat_hash'], 'HASH-XYZ');

      final decoded = jsonDecode(row['items_json'] as String) as List;
      expect(decoded, hasLength(1));
      final item = ItemCarrito.fromJson(Map<String, dynamic>.from(decoded.first as Map));
      expect(item.producto.nombre, 'Lapicero Azul');
      expect(item.cantidad, 3);
      expect(item.precioActual, 8.50);
    });

    test('deduplica por correlativo en mayúsculas y prevalecen datos de nube', () {
      final locales = [
        {
          'id': 7,
          'correlativo': 'f001-00005',
          'creado_at': '2026-12-17T10:00:00Z',
          'total': 118.0,
          'anulado': 0,
          'sincronizado': 0,
          'alias_vendedor': 'LOCAL_USER',
          'items_json': '[{"producto_id":"1","producto_nombre":"Local Item","cantidad":1,"precio":118}]',
        },
      ];
      final remotos = [
        {
          'id': 'uuid-f5',
          'correlativo': 'F001-00005',
          'created_at': '2026-12-17T10:00:05Z',
          'total': 118.0,
          'anulado': true,
          'alias_vendedor': 'NUBE_USER',
          'estado_sunat': 'aceptado',
          'sunat_hash': 'HASH-F5',
          'sunat_qr_string': 'QR-F5',
          'venta_items': [
            {
              'producto_id': 1,
              'producto_nombre_snapshot': 'Nube Item',
              'cantidad': 1,
              'precio_unitario': 118.0,
              'subtotal': 118.0,
              'presentacion_id': 'unid',
            },
          ],
        },
      ];

      final res = BoletasHistorialMerger.fusionarHistorial(
        locales: locales,
        remotos: remotos,
      );

      expect(res.ventas, hasLength(1));
      final row = res.ventas.first;
      expect(row['id'], 7);
      expect(row['sincronizado'], 1);
      expect(row['anulado'], 1);
      expect(row['alias_vendedor'], 'NUBE_USER');
      expect(row['estado_sunat'], 'aceptado');
      expect(res.sunatMap['F001-00005']?['sunat_qr_string'], 'QR-F5');
    });

    test('ordena por fecha descendente y funciona offline con solo locales', () {
      final locales = [
        {
          'id': 1,
          'correlativo': 'B001-00001',
          'creado_at': '2026-12-16T08:00:00Z',
          'total': 10.0,
          'anulado': 0,
          'sincronizado': 0,
        },
        {
          'id': 2,
          'correlativo': 'B001-00002',
          'creado_at': '2026-12-17T09:00:00Z',
          'total': 20.0,
          'anulado': 0,
          'sincronizado': 0,
        },
      ];

      final res = BoletasHistorialMerger.fusionarHistorial(
        locales: locales,
        remotos: const [],
      );

      expect(res.ventas.map((v) => v['correlativo']).toList(), [
        'B001-00002',
        'B001-00001',
      ]);
      expect(res.sunatMap, isEmpty);
    });
  });
}
