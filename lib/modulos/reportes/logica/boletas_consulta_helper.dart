import '../../../servicios/servicio_db_local.dart';
import '../../../servicios/servicio_supabase.dart';
import '../../../servicios/sunat/servicio_sunat.dart';
import '../../../utilidades/registro_app.dart';
import 'boletas_historial_merger.dart';

/// Filtros disponibles en la pantalla de historial de boletas y facturas.
enum FiltroBoleta {
  /// Muestra todas las ventas cargadas.
  todas,

  /// Muestra solo comprobantes no anulados.
  vigentes,

  /// Muestra solo comprobantes anulados.
  anuladas,

  /// Muestra solo comprobantes pendientes de sincronización en nube.
  pendientesSync,

  /// Muestra la pestaña de Comunicaciones de Baja (RA) en SUNAT.
  bajasSunat,
}

/// Resultado consolidado de la carga de historial local y remoto.
class ResultadoCargaBoletas {
  /// Lista fusionada y ordenada de ventas locales y remotas.
  final List<Map<String, dynamic>> ventas;

  /// Mapa de estado SUNAT indexado por correlativo.
  final Map<String, Map<String, dynamic>> sunatMap;

  /// Crea el resultado consolidado de la consulta de boletas.
  const ResultadoCargaBoletas({
    required this.ventas,
    required this.sunatMap,
  });
}

/// Utilidades de consulta, fusión y filtrado para el historial de boletas.
abstract final class BoletasConsultaHelper {
  /// Límite de registros consultados por página en historial local y remoto.
  static const int limiteHistorial = 120;

  /// Límite de registros consultados en el historial de bajas SUNAT.
  static const int limiteBajas = 80;

  /// Extrae un correlativo de un texto de ticket o QR SUNAT.
  static String? extraerCorrelativoEscaneado(String payload) {
    final match = RegExp(
      r'(?:B\d{3}|F\d{3}|NV\d{2})[-\s|]\d{4,8}',
      caseSensitive: false,
    ).firstMatch(payload);
    return match?.group(0)?.replaceAll(RegExp(r'[-\s|]'), '-').toUpperCase();
  }

  /// Carga historial local y remoto, fusiona duplicados y completa estados SUNAT faltantes.
  static Future<ResultadoCargaBoletas> cargarHistorial({
    required String query,
  }) async {
    final resultados = await Future.wait<List<Map<String, dynamic>>>([
      ServicioDbLocal.buscarVentasPorCorrelativo(query, limit: limiteHistorial),
      _cargarHistorialRemotoSeguro(query),
    ]);
    final merged = BoletasHistorialMerger.fusionarHistorial(
      locales: resultados[0],
      remotos: resultados[1],
    );
    final sunatMap = Map<String, Map<String, dynamic>>.from(merged.sunatMap);
    await _completarEstadosSunatFaltantes(merged.ventas, sunatMap);
    return ResultadoCargaBoletas(ventas: merged.ventas, sunatMap: sunatMap);
  }

  /// Obtiene el listado reciente de Comunicaciones de Baja (RA) desde SUNAT.
  static Future<List<Map<String, dynamic>>> cargarBajasSunat() {
    return ServicioSunat().obtenerHistorialBajasSunat(limit: limiteBajas);
  }

  /// Filtra la lista de [ventas] según el [filtro] seleccionado.
  static List<Map<String, dynamic>> filtrarVentas(
    List<Map<String, dynamic>> ventas,
    FiltroBoleta filtro,
  ) {
    return ventas.where((v) => _coincideFiltro(v, filtro)).toList();
  }

  /// Filtra las [bajas] SUNAT por texto libre en RA, correlativo, ticket, motivo, alias o estado.
  static List<Map<String, dynamic>> filtrarBajas(
    List<Map<String, dynamic>> bajas,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return bajas;
    return bajas.where((b) {
      final texto = [
        b['identificador_ra'],
        b['correlativo'],
        b['ticket_sunat'],
        b['motivo'],
        b['solicitado_alias'],
        b['estado_sunat'],
      ].map((e) => (e ?? '').toString().toLowerCase()).join(' ');
      return texto.contains(q);
    }).toList();
  }

  /// Indica si el comprobante se encuentra esperando aprobación del administrador.
  static bool esPendienteAprobacion(
    Map<String, dynamic> row,
    Map<String, Map<String, dynamic>> sunatMap,
  ) {
    final corrStr = (row['correlativo'] ?? '').toString().trim();
    final estadoLocal = (row['estado_sunat'] ?? '').toString().toLowerCase();
    final estadoRemoto =
        (sunatMap[corrStr]?['estado_sunat'] ?? '').toString().toLowerCase();
    return estadoLocal == 'pendiente_aprobacion' ||
        estadoRemoto == 'pendiente_aprobacion';
  }

  /// Calcula la suma monetaria de la lista de [ventas] visibles.
  static double calcularTotalVisible(List<Map<String, dynamic>> ventas) {
    return ventas.fold<double>(
      0,
      (sum, v) => sum + ((v['total'] ?? 0) as num).toDouble(),
    );
  }

  static bool _coincideFiltro(Map<String, dynamic> venta, FiltroBoleta filtro) {
    final anulada = (venta['anulado'] ?? 0) == 1;
    final synced = (venta['sincronizado'] ?? 0) == 1;
    switch (filtro) {
      case FiltroBoleta.vigentes:
        return !anulada;
      case FiltroBoleta.anuladas:
        return anulada;
      case FiltroBoleta.pendientesSync:
        return !synced;
      case FiltroBoleta.bajasSunat:
        return false;
      case FiltroBoleta.todas:
        return true;
    }
  }

  static Future<List<Map<String, dynamic>>> _cargarHistorialRemotoSeguro(
    String query,
  ) async {
    try {
      return await ServicioSupabase.obtenerHistorialVentasRemoto(
        query: query,
        limit: limiteHistorial,
      ).timeout(const Duration(seconds: 8));
    } catch (e) {
      RegistroApp.warn(
        'Historial remoto no disponible (modo offline): $e',
        tag: 'BOLETAS',
      );
      return const [];
    }
  }

  static Future<void> _completarEstadosSunatFaltantes(
    List<Map<String, dynamic>> ventas,
    Map<String, Map<String, dynamic>> sunatMap,
  ) async {
    final corrsFaltantes = ventas
        .map((r) => (r['correlativo'] ?? '').toString().trim())
        .where(
          (c) =>
              (c.toUpperCase().startsWith('F') ||
                  c.toUpperCase().startsWith('B')) &&
              !sunatMap.containsKey(c),
        )
        .toList();
    if (corrsFaltantes.isEmpty) return;
    final extraSunat = await ServicioSunat()
        .obtenerEstadosSunatPorCorrelativos(corrsFaltantes);
    sunatMap.addAll(extraSunat);
  }
}
