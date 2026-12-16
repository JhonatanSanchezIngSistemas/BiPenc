import 'package:flutter_test/flutter_test.dart';
import 'package:bipenc/datos/modelos/metodo_pago.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/presentacion.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/datos/modelos/sunat/comprobante_electronico.dart';
import 'package:bipenc/servicios/sunat/generador_qr_sunat.dart';
import 'package:bipenc/servicios/sunat/generador_ubl21.dart';
import 'package:bipenc/servicios/sunat/servicio_sunat.dart';

void main() {
  group('Módulo Fiscal y Emisión SUNAT (UBL 2.1 y QR)', () {
    test('GeneradorQrSunat construye cadena canónica de 10 campos con plecas',
        () {
      final qrString = GeneradorQrSunat.construirCadena(
        rucEmisor: '20601234567',
        tipoComprobante: '03',
        serie: 'B001',
        correlativo: 42,
        totalIgv: 18.0,
        totalVenta: 118.0,
        fechaEmision: DateTime(2026, 9, 19),
        tipoDocCliente: '1',
        numDocCliente: '72839102',
        hashDigest: 'abc123digest==',
      );

      final campos = qrString.split('|');
      expect(campos.length, equals(10));
      expect(campos[0], equals('20601234567')); // RUC emisor
      expect(campos[1], equals('03')); // Boleta
      expect(campos[2], equals('B001')); // Serie
      expect(campos[3], equals('00000042')); // Número padLeft 8
      expect(campos[4], equals('18.00')); // IGV
      expect(campos[5], equals('118.00')); // Total
      expect(campos[6], equals('2026-09-19')); // Fecha
      expect(campos[7], equals('1')); // Tipo doc cliente (DNI)
      expect(campos[8], equals('72839102')); // Doc cliente
      expect(campos[9], equals('abc123digest==')); // Hash
    });

    test('GeneradorUbl21 genera XML estándar con namespaces e InvoiceLines',
        () {
      const emisor = EmisorSunat(
        ruc: '20601234567',
        razonSocial: 'LIBRERÍA BIPENC S.A.C.',
      );
      const cliente = ClienteSunat(
        tipoDocumento: TipoDocumentoIdentidadSunat.dni,
        numeroDocumento: '72839102',
        razonSocial: 'JUAN PÉREZ',
      );
      const item = ItemComprobanteSunat(
        numeroItem: 1,
        codigoProducto: 'P01',
        descripcion: 'CUADERNO RAYADO',
        cantidad: 2,
        valorUnitario: 5.0,
        precioUnitario: 5.9,
        igv: 1.8,
        total: 11.8,
      );

      final comprobante = ComprobanteElectronico(
        tipoComprobante: TipoComprobanteSunat.boleta,
        serie: 'B001',
        numero: 1,
        fechaEmision: DateTime(2026, 9, 19, 14, 30),
        emisor: emisor,
        cliente: cliente,
        items: const [item],
        operacionGravada: 10.0,
        igv: 1.8,
        total: 11.8,
      );

      final xml = GeneradorUbl21.generarXml(comprobante);
      expect(xml, contains('urn:oasis:names:specification:ubl:schema:xsd:Invoice-2'));
      expect(xml, contains('<cbc:ID>B001-00000001</cbc:ID>'));
      expect(xml, contains('<cbc:InvoiceTypeCode listID="0101">03</cbc:InvoiceTypeCode>'));
      expect(xml, contains('<cbc:RegistrationName><![CDATA[LIBRERÍA BIPENC S.A.C.]]></cbc:RegistrationName>'));
      expect(xml, contains('<cbc:RegistrationName><![CDATA[JUAN PÉREZ]]></cbc:RegistrationName>'));
      expect(xml, contains('<cbc:TaxAmount currencyID="PEN">1.80</cbc:TaxAmount>'));
      expect(xml, contains('<cbc:PayableAmount currencyID="PEN">11.80</cbc:PayableAmount>'));

      final digest = GeneradorUbl21.calcularDigest(xml);
      expect(digest, isNotEmpty);
    });

    test('ServicioSunat orquesta conversión de Venta a emisión y QR completo',
        () {
      final presentacion = Presentacion(
        id: 'pres_1',
        skuCode: 'SKU-01',
        name: 'UNIDAD',
        conversionFactor: 1.0,
        prices: [PuntoPrecio(type: 'NORMAL', amount: 2.0)],
      );

      final producto = Producto(
        id: 'prod_1',
        skuCode: 'SKU-01',
        nombre: 'Lápiz 2B',
        categoria: 'Útiles',
        presentaciones: [presentacion],
      );

      final venta = Venta(
        id: 'v_101',
        fecha: DateTime(2026, 9, 19, 10, 0),
        tipoComprobante: TipoComprobante.boleta,
        documentoCliente: '72839102',
        nombreCliente: 'María López',
        correlativo: 'B001-00000055',
        operacionGravada: 8.47,
        igv: 1.53,
        total: 10.0,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 10.0,
        vuelto: 0.0,
        items: [
          ItemCarrito(
            producto: producto,
            presentacion: presentacion,
            cantidad: 5,
          )
        ],
      );

      final config = {
        'ruc': '20609999999',
        'razon_social': 'BI PENC PERU S.A.C.',
      };

      final servicio = ServicioSunat();
      final comprobante = servicio.construirComprobante(
        venta: venta,
        configEmpresa: config,
      );

      expect(comprobante.tipoComprobante, equals(TipoComprobanteSunat.boleta));
      expect(comprobante.cliente.tipoDocumento,
          equals(TipoDocumentoIdentidadSunat.dni));
      expect(comprobante.emisor.ruc, equals('20609999999'));

      final resultado = servicio.procesarEmision(comprobante);
      expect(resultado.xml, contains('BI PENC PERU S.A.C.'));
      expect(resultado.digestValue, isNotEmpty);
      expect(resultado.qrString, contains('20609999999|03|B001|00000055'));
    });

    test('construirComprobante lanza StateError si RUC no está configurado', () {
      final venta = Venta(
        id: 'B001-00000056',
        correlativo: 'B001-00000056',
        fecha: DateTime(2026, 4, 15, 11, 0),
        tipoComprobante: TipoComprobante.boleta,
        documentoCliente: '12345678',
        operacionGravada: 10.0,
        igv: 1.8,
        total: 11.8,
        metodoPago: MetodoPago.efectivo,
        montoRecibido: 12.0,
        vuelto: 0.2,
        items: const [],
      );

      final servicio = ServicioSunat();
      expect(
        () => servicio.construirComprobante(venta: venta, configEmpresa: {}),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'RUC de empresa no configurado en empresa_config',
          ),
        ),
      );
      expect(
        () => servicio.construirComprobante(
          venta: venta,
          configEmpresa: {'ruc': '   '},
        ),
        throwsStateError,
      );
    });
  });
}
