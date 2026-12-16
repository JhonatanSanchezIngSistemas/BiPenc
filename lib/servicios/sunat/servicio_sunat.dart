import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/datos/modelos/sunat/comprobante_electronico.dart';
import 'package:bipenc/servicios/sunat/generador_qr_sunat.dart';
import 'package:bipenc/servicios/sunat/generador_ubl21.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Servicio orquestador de facturacion electronica SUNAT / OSE y contingencia.
class ServicioSunat {
  static final ServicioSunat _instance = ServicioSunat._();
  factory ServicioSunat() => _instance;
  ServicioSunat._();

  /// Construye una entidad [ComprobanteElectronico] a partir de una [Venta].
  ComprobanteElectronico construirComprobante({
    required Venta venta,
    required Map<String, dynamic> configEmpresa,
  }) {
    final tipo = venta.tipoComprobante == TipoComprobante.factura
        ? TipoComprobanteSunat.factura
        : TipoComprobanteSunat.boleta;

    final tipoDocCliente =
        TipoDocumentoIdentidadSunat.inferir(venta.documentoCliente);

    final ruc = configEmpresa['ruc']?.toString().trim() ?? '';
    if (ruc.isEmpty) {
      throw StateError('RUC de empresa no configurado en empresa_config');
    }

    final emisor = EmisorSunat(
      ruc: ruc,
      razonSocial:
          configEmpresa['razon_social']?.toString() ?? 'LIBRERÍA BIPENC',
      direccion: configEmpresa['direccion']?.toString() ?? '',
    );

    final cliente = ClienteSunat(
      tipoDocumento: tipoDocCliente,
      numeroDocumento:
          venta.documentoCliente.isEmpty ? '-' : venta.documentoCliente,
      razonSocial: venta.nombreCliente ?? 'CLIENTES VARIOS',
    );

    final items = _mapearItems(venta);
    final (serie, numero) = _extraerSerieNumero(venta);

    return ComprobanteElectronico(
      tipoComprobante: tipo,
      serie: serie,
      numero: numero,
      fechaEmision: venta.fecha,
      emisor: emisor,
      cliente: cliente,
      items: items,
      operacionGravada: venta.operacionGravada,
      igv: venta.igv,
      total: venta.total,
    );
  }

  /// Genera el XML UBL 2.1 y la cadena canonica del QR para el comprobante.
  ({String xml, String digestValue, String qrString}) procesarEmision(
    ComprobanteElectronico comprobante,
  ) {
    final xml = GeneradorUbl21.generarXml(comprobante);
    final digest = GeneradorUbl21.calcularDigest(xml);

    final comprobanteConHash = ComprobanteElectronico(
      tipoComprobante: comprobante.tipoComprobante,
      serie: comprobante.serie,
      numero: comprobante.numero,
      fechaEmision: comprobante.fechaEmision,
      emisor: comprobante.emisor,
      cliente: comprobante.cliente,
      items: comprobante.items,
      operacionGravada: comprobante.operacionGravada,
      igv: comprobante.igv,
      total: comprobante.total,
      digestValue: digest,
    );

    final qrString = GeneradorQrSunat.desdeComprobante(comprobanteConHash);

    return (xml: xml, digestValue: digest, qrString: qrString);
  }

  /// Registra el comprobante en la cola de contingencia local de 72 horas.
  void registrarContingencia(ComprobanteElectronico c, String motivo) {
    RegistroApp.warn(
      'Comprobante ${c.idCompleto} marcado en CONTINGENCIA (Pendiente_Sync_72h): $motivo',
      tag: 'SUNAT_CONTINGENCIA',
    );
  }

  /// Emite Boleta (03) o Factura (01) vía Edge Function `emitir-comprobante`.
  Future<ResultadoEmisionSunat?> emitirComprobanteRemoto({
    required Venta venta,
    String? ventaIdSupabase,
    String? direccionCliente,
  }) async {
    if (venta.tipoComprobante == TipoComprobante.notaVenta) return null;
    if (ventaIdSupabase == null || ventaIdSupabase.trim().isEmpty) {
      RegistroApp.warn(
        'Emisión SUNAT omitida: la venta aún no tiene ID persistido en servidor.',
        tag: 'SUNAT_EMISION',
      );
      return null;
    }

    final tipoCod = venta.tipoComprobante == TipoComprobante.factura ? '01' : '03';
    final (serie, numero) = _extraerSerieNumero(venta);
    final idempotencyKey = (venta.idempotencyKey?.trim().isNotEmpty ?? false)
        ? venta.idempotencyKey!.trim()
        : ventaIdSupabase.trim();

    final body = <String, dynamic>{
      'venta_id': ventaIdSupabase.trim(),
      'idempotency_key': idempotencyKey,
      'tipo_comprobante': tipoCod,
      if (direccionCliente != null && direccionCliente.trim().isNotEmpty)
        'cliente_direccion': direccionCliente.trim(),
    };

    try {
      final res = await Supabase.instance.client.functions
          .invoke('emitir-comprobante', body: body)
          .timeout(const Duration(seconds: 20));
      final raw = res.data;
      final Map<String, dynamic>? data = raw is Map<String, dynamic>
          ? raw
          : (raw is String ? jsonDecode(raw) as Map<String, dynamic>? : null);
      if (data == null || data['error'] != null) {
        RegistroApp.warn(
          'emitir-comprobante devolvió error para $serie-$numero: ${data?['error']}',
          tag: 'SUNAT_EMISION',
        );
        return null;
      }
      final parsed = ResultadoEmisionSunat.fromMap(data);
      RegistroApp.info(
        'SUNAT ${parsed.estadoSunat} ($serie-$numero) via ${parsed.provider}',
        tag: 'SUNAT_EMISION',
      );
      return parsed;
    } catch (e) {
      RegistroApp.warn(
        'Error invocando emitir-comprobante ($serie-$numero): $e',
        tag: 'SUNAT_EMISION',
      );
      return null;
    }
  }

  /// Reenvía o emite a SUNAT un comprobante ya registrado en Supabase por [correlativo],
  /// sin volver a crear la venta ni duplicar stock (idempotente).
  Future<ResultadoEmisionSunat> emitirPendientePorCorrelativo(
    String correlativo,
  ) async {
    final corr = correlativo.trim();
    if (corr.isEmpty) {
      throw Exception('Correlativo vacío.');
    }
    final ventaRow = await Supabase.instance.client
        .from('ventas')
        .select('id, sunat_tipo_cod, tipo_comprobante_cod, anulado')
        .eq('correlativo', corr)
        .maybeSingle()
        .timeout(const Duration(seconds: 12));

    if (ventaRow == null) {
      throw Exception('La venta $corr aún no está sincronizada en Supabase.');
    }
    if (ventaRow['anulado'] == true) {
      throw Exception('La venta $corr está anulada.');
    }
    final ventaId = ventaRow['id']?.toString() ?? '';
    final tipo = (ventaRow['sunat_tipo_cod'] ?? ventaRow['tipo_comprobante_cod'] ?? '')
        .toString()
        .trim();
    if (tipo != '01' && tipo != '03') {
      throw Exception('$corr es Nota de Venta interna y no se envía a SUNAT.');
    }

    final res = await Supabase.instance.client.functions
        .invoke('emitir-comprobante', body: {
          'venta_id': ventaId,
          'idempotency_key': ventaId,
          'tipo_comprobante': tipo,
        })
        .timeout(const Duration(seconds: 25));

    final raw = res.data;
    final Map<String, dynamic>? data = raw is Map<String, dynamic>
        ? raw
        : (raw is String ? jsonDecode(raw) as Map<String, dynamic>? : null);
    if (data == null || data['error'] != null) {
      throw Exception(data?['error']?.toString() ?? 'Error emitiendo $corr en SUNAT.');
    }
    return ResultadoEmisionSunat.fromMap(data);
  }

  /// Obtiene en lote el estado SUNAT, hash y QR oficial desde Supabase para una lista de correlativos.
  Future<Map<String, Map<String, dynamic>>> obtenerEstadosSunatPorCorrelativos(
    List<String> correlativos,
  ) async {
    final limpios = correlativos
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (limpios.isEmpty) return const {};

    try {
      final rows = await Supabase.instance.client
          .from('ventas')
          .select('correlativo, estado_sunat, sunat_hash, sunat_qr_string')
          .inFilter('correlativo', limpios)
          .limit(200)
          .timeout(const Duration(seconds: 8));
      final map = <String, Map<String, dynamic>>{};
      for (final raw in rows) {
        final corr = raw['correlativo']?.toString().trim() ?? '';
        if (corr.isNotEmpty) {
          map[corr] = Map<String, dynamic>.from(raw);
        }
      }
      return map;
    } catch (e) {
      RegistroApp.warn('No se pudo consultar estados SUNAT en lote: $e', tag: 'SUNAT');
      return const {};
    }
  }

  List<ItemComprobanteSunat> _mapearItems(Venta venta) {
    return List.generate(venta.items.length, (i) {
      final it = venta.items[i];
      final totalLinea = it.subtotal;
      final gravadaLinea = (totalLinea / 1.18 * 100).roundToDouble() / 100.0;
      final igvLinea =
          ((totalLinea - gravadaLinea) * 100).roundToDouble() / 100.0;
      final valorUnit = it.cantidad > 0 ? (gravadaLinea / it.cantidad) : 0.0;

      return ItemComprobanteSunat(
        numeroItem: i + 1,
        codigoProducto: it.producto.id,
        descripcion: it.producto.nombre,
        cantidad: it.cantidad.toDouble(),
        valorUnitario: valorUnit,
        precioUnitario: it.precioActual,
        igv: igvLinea,
        total: totalLinea,
      );
    });
  }

  (String, int) _extraerSerieNumero(Venta venta) {
    final cor = venta.correlativo ?? '${venta.serie}-1';
    final parts = cor.split('-');
    final serie = parts.isNotEmpty ? parts[0] : venta.serie;
    final numero = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
    return (serie, numero);
  }
}

class ResultadoEmisionSunat {
  final String provider;
  final String estadoSunat;
  final String? sunatHash;
  final String? qrString;
  final String? pdfUrl;
  final String? xmlUrl;
  final String? cdrUrl;
  final String? sunatDescription;

  const ResultadoEmisionSunat({
    required this.provider,
    required this.estadoSunat,
    this.sunatHash,
    this.qrString,
    this.pdfUrl,
    this.xmlUrl,
    this.cdrUrl,
    this.sunatDescription,
  });

  factory ResultadoEmisionSunat.fromMap(Map<String, dynamic> m) {
    return ResultadoEmisionSunat(
      provider: (m['provider'] ?? 'nubefact_demo').toString(),
      estadoSunat: (m['estado_sunat'] ?? 'pendiente').toString(),
      sunatHash: m['sunat_hash']?.toString(),
      qrString: m['qr_string']?.toString(),
      pdfUrl: m['pdf_url']?.toString(),
      xmlUrl: m['xml_url']?.toString(),
      cdrUrl: m['cdr_url']?.toString(),
      sunatDescription: m['sunat_description']?.toString(),
    );
  }
}
