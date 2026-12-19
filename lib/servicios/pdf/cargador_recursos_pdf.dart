import 'dart:io';
import 'package:flutter/foundation.dart' show consolidateHttpClientResponseBytes;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;
import 'package:bipenc/datos/logica/calculador_fiscal.dart';
import 'package:bipenc/datos/modelos/configuracion_negocio.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/pdf/formateador_pdf.dart';
import 'package:bipenc/servicios/pdf/modelos_pdf.dart';
import 'package:bipenc/servicios/pdf/tema_pdf.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Cargador de recursos externos, logos, configuración de empresa e ítems PDF.
class CargadorRecursosPdf {
  CargadorRecursosPdf._();

  /// Resuelve los datos de empresa usando override explícito o SQLite local.
  static Future<EmpresaPdf> resolverEmpresa(
    Map<String, dynamic>? overrideMap,
    ConfiguracionNegocio? configNegocio,
  ) async {
    if (overrideMap != null) {
      return EmpresaPdf.fromMap(overrideMap, configNegocio);
    }
    try {
      final cfg = await ServicioDbLocal.getEmpresaConfig();
      return EmpresaPdf.fromMap(cfg, configNegocio);
    } catch (e, st) {
      RegistroApp.warn(
        'Usando configuración de empresa por defecto para PDF',
        tag: 'PDF',
        error: e,
        stackTrace: st,
      );
      return EmpresaPdf.fromMap(null, configNegocio);
    }
  }

  /// Carga el logotipo personalizado o recurre al isotipo por defecto.
  static Future<pw.MemoryImage?> cargarLogo(String? pathOrUrl) async {
    if (pathOrUrl != null && pathOrUrl.trim().isNotEmpty) {
      final custom = await _cargarLogoPersonalizado(pathOrUrl.trim());
      if (custom != null) return custom;
    }
    return _cargarLogoPorDefecto();
  }

  /// Mapea ítems del carrito en filas imprimibles con valor unitario sin IGV.
  static List<FilaItemPdf> mapearItems(
    List<ItemCarrito> items,
    double tasaIgv,
  ) {
    return items.map((i) {
      final pUnit = i.precioActual;
      final vUnit = i.afectacionIgv == '10'
          ? CalculadorFiscal.calcularSubtotal(pUnit, tasa: tasaIgv)
          : CalculadorFiscal.redondear(pUnit);
      return FilaItemPdf(
        cant: i.cantidad,
        unidad: FormateadorPdf.formatearUnidad(i.presentacion.name),
        nombre: i.producto.nombre,
        sku: i.producto.skuCode,
        valorUnitario: vUnit,
        precioUnitario: pUnit,
        importe: i.subtotal,
      );
    }).toList();
  }

  /// Recupera ítems desde el backend cuando el comprobante no trae detalle local.
  static Future<List<FilaItemPdf>> obtenerItemsFallback({
    String? ventaId,
    String? correlativo,
    double tasaIgv = 0.18,
  }) async {
    try {
      final res = await ServicioBackend.fetchVentaItemsSimple(
        ventaId: ventaId,
        correlativo: correlativo,
      );
      return res.map((e) => _filaDesdeMapa(e, tasaIgv)).toList();
    } catch (e, st) {
      RegistroApp.warn(
        'Fallback remoto de ítems no disponible para PDF',
        tag: 'PDF',
        error: e,
        stackTrace: st,
      );
      return const [];
    }
  }

  static FilaItemPdf _filaDesdeMapa(Map<String, dynamic> e, double tasaIgv) {
    final pUnit = ((e['precio_unitario'] ?? 0) as num).toDouble();
    final importe = ((e['subtotal'] ?? 0) as num).toDouble();
    return FilaItemPdf(
      cant: (e['cantidad'] as num?)?.toInt() ?? 0,
      unidad: FormateadorPdf.formatearUnidad(e['unidad']?.toString()),
      nombre: (e['descripcion'] ?? e['producto_id'] ?? '').toString(),
      sku: (e['sku'] ?? e['producto_id'] ?? '').toString(),
      valorUnitario: CalculadorFiscal.calcularSubtotal(pUnit, tasa: tasaIgv),
      precioUnitario: pUnit,
      importe: importe,
    );
  }

  static Future<pw.MemoryImage?> _cargarLogoPersonalizado(
    String pathOrUrl,
  ) async {
    try {
      if (pathOrUrl.startsWith('http')) {
        return await _cargarLogoHttp(pathOrUrl);
      }
      final file = File(pathOrUrl);
      if (await file.exists()) {
        return pw.MemoryImage(await file.readAsBytes());
      }
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo cargar logo personalizado, usando isotipo por defecto',
        tag: 'PDF',
        error: e,
        stackTrace: st,
      );
    }
    return null;
  }

  static Future<pw.MemoryImage?> _cargarLogoHttp(String url) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) return null;
      final bytes = await consolidateHttpClientResponseBytes(response);
      return pw.MemoryImage(bytes);
    } finally {
      client.close();
    }
  }

  static Future<pw.MemoryImage?> _cargarLogoPorDefecto() async {
    try {
      final data = await rootBundle.load(TemaPdf.defaultLogoAsset);
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo cargar isotipo desde assets, intentando archivo local',
        tag: 'PDF',
        error: e,
        stackTrace: st,
      );
      return _cargarLogoLocalFallback();
    }
  }

  static Future<pw.MemoryImage?> _cargarLogoLocalFallback() async {
    final localFile = File(TemaPdf.defaultLogoAsset);
    if (!await localFile.exists()) return null;
    try {
      return pw.MemoryImage(await localFile.readAsBytes());
    } catch (e, st) {
      RegistroApp.warn(
        'Error leyendo archivo local de isotipo',
        tag: 'PDF',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }
}
