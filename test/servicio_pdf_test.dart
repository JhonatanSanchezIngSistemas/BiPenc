import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_pdf.dart';

class _FakePathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  _FakePathProviderPlatform(this._tempPath);
  final String _tempPath;

  @override
  Future<String?> getTemporaryPath() async => _tempPath;
}

ItemCarrito _crearItem({
  required String id,
  required String sku,
  required String nombre,
  required double precio,
  int cantidad = 1,
  String unidad = 'UNIDAD',
  String afectacionIgv = '10',
}) {
  final presentacion = Presentacion(
    id: 'pres_$id',
    skuCode: sku,
    name: unidad,
    conversionFactor: 1,
    prices: [PuntoPrecio(type: 'NORMAL', amount: precio)],
  );
  final producto = Producto(
    id: id,
    skuCode: sku,
    nombre: nombre,
    presentaciones: [presentacion],
  );
  return ItemCarrito(
    producto: producto,
    presentacion: presentacion,
    cantidad: cantidad,
    afectacionIgv: afectacionIgv,
  );
}

void main() {
  const empresaConfigMock = <String, dynamic>{
    'ruc': '20539028121',
    'razon_social': 'EXCLUSIVIDADES JEAN CLAUDIO E.I.R.L.',
    'direccion': 'Calle Alfonso Ugarte Nro. 1338, Chiclayo - Lambayeque',
    'telefono': '+51 979 657 330',
    'ticket_footer': 'Gracias por su compra en Exclusividades Jean Claudio',
    'pdf_terminos': 'Todo cambio se realiza dentro de los 7 días calendario.',
  };

  group('ServicioPdf helpers fiscales y formato', () {
    test('formatearCorrelativo rellena a 8 dígitos', () {
      expect(ServicioPdf.formatearCorrelativo('f001-8'), 'F001-00000008');
      expect(ServicioPdf.formatearCorrelativo('B001-00000123'), 'B001-00000123');
      expect(ServicioPdf.formatearCorrelativo('NV01-42'), 'NV01-00000042');
    });

    test('convertirMontoALetras genera texto legal SUNAT en soles', () {
      expect(
        ServicioPdf.convertirMontoALetras(0.0),
        'SON: CERO CON 00/100 SOLES',
      );
      expect(
        ServicioPdf.convertirMontoALetras(100.0),
        'SON: CIEN CON 00/100 SOLES',
      );
      expect(
        ServicioPdf.convertirMontoALetras(118.50),
        'SON: CIENTO DIECIOCHO CON 50/100 SOLES',
      );
      expect(
        ServicioPdf.convertirMontoALetras(1234.05),
        'SON: MIL DOSCIENTOS TREINTA Y CUATRO CON 05/100 SOLES',
      );
    });
  });

  group('ServicioPdf generación de bytes PDF A4', () {
    test('genera bytes PDF válidos (%PDF-) para Factura Electrónica ACEPTADA',
        () async {
      final items = [
        _crearItem(
          id: 'p1',
          sku: 'LIB-001',
          nombre: 'Cuaderno Universitario A4 100 hojas',
          precio: 11.80,
          cantidad: 10,
          unidad: 'UND',
        ),
        _crearItem(
          id: 'p2',
          sku: 'EXO-002',
          nombre: 'Libro Educativo Exonerado',
          precio: 35.00,
          cantidad: 1,
          unidad: 'UND',
          afectacionIgv: '20',
        ),
      ];

      final bytes = await ServicioPdf.buildVentaPdfBytes(
        items: items,
        total: 153.00,
        vendedor: 'JHONATAN',
        correlativo: 'F001-8',
        cliente: 'COMERCIAL ANDINA S.A.C.',
        dniRuc: '20601234567',
        direccionCliente: 'Av. Balta 450, Chiclayo',
        tipo: 'FACTURA ELECTRÓNICA',
        metodoPago: 'TRANSFERENCIA',
        hashCpb: 'AbCdEf1234567890HashSunat==',
        estadoSunat: 'ACEPTADO',
        fechaEmision: DateTime.utc(2026, 4, 15, 19, 30),
        empresaConfigOverride: empresaConfigMock,
      );

      expect(bytes.length, greaterThan(1500));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('genera bytes PDF válidos (%PDF-) para Boleta Electrónica PENDIENTE',
        () async {
      final items = [
        _crearItem(
          id: 'p3',
          sku: 'LAP-010',
          nombre: 'Lapicero Gel Azul 0.5mm',
          precio: 4.50,
          cantidad: 4,
          unidad: 'CAJA',
        ),
      ];

      final bytes = await ServicioPdf.buildVentaPdfBytes(
        items: items,
        total: 18.00,
        vendedor: 'CAJA 01',
        correlativo: 'B001-125',
        cliente: 'MARIA LOPEZ',
        dniRuc: '45678912',
        tipo: 'BOLETA ELECTRÓNICA',
        metodoPago: 'EFECTIVO',
        montoRecibido: 20.00,
        vuelto: 2.00,
        estadoSunat: 'PENDIENTE',
        empresaConfigOverride: empresaConfigMock,
      );

      expect(bytes.length, greaterThan(1500));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('genera bytes PDF válidos (%PDF-) para Nota de Venta ANULADA',
        () async {
      final items = [
        _crearItem(
          id: 'p4',
          sku: 'MOC-009',
          nombre: 'Mochila Escolar Reforzada',
          precio: 89.90,
          cantidad: 1,
        ),
      ];

      final bytes = await ServicioPdf.buildVentaPdfBytes(
        items: items,
        total: 89.90,
        vendedor: 'CAJA 02',
        correlativo: 'NV01-42',
        tipo: 'NOTA DE VENTA',
        metodoPago: 'YAPE',
        estadoSunat: 'ANULADO',
        empresaConfigOverride: empresaConfigMock,
      );

      expect(bytes.length, greaterThan(1500));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('generateVentaPdf escribe archivo PDF real en disco', () async {
      final tempDir = await Directory.systemTemp.createTemp('bipenc_pdf_test_');
      final previousPlatform = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
      try {
        final items = [
          _crearItem(
            id: 'p5',
            sku: 'SKU-500',
            nombre: 'Resma Papel Bond A4 75gr',
            precio: 23.60,
            cantidad: 2,
          ),
        ];

        final file = await ServicioPdf.generateVentaPdf(
          items: items,
          total: 47.20,
          vendedor: 'ADMIN',
          correlativo: 'F001-00000008',
          cliente: 'EMPRESA DEMO E.I.R.L.',
          dniRuc: '20539028121',
          tipo: 'FACTURA ELECTRÓNICA',
          metodoPago: 'YAPE',
          hashCpb: 'DigestTestHash==',
          empresaConfigOverride: empresaConfigMock,
        );

        expect(await file.exists(), isTrue);
        final fileBytes = await file.readAsBytes();
        expect(ascii.decode(fileBytes.sublist(0, 5)), '%PDF-');
      } finally {
        PathProviderPlatform.instance = previousPlatform;
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
