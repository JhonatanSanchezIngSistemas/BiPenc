import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:bipenc/base/llaves.dart';
import 'package:bipenc/datos/modelos/cliente.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_backend.dart';
import 'package:bipenc/servicios/servicio_busqueda_documento.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Servicio de dominio para búsqueda de productos, vinculación de códigos,
/// validación de stock y consulta de documentos (DNI/RUC) en caja.
class CajaBusquedaService {
  final ServicioBusquedaDocumento _documentLookupService;
  static const Duration _stockFlagTtl = Duration(minutes: 5);

  bool? _stockHabilitadoCache;
  DateTime _lastStockFlagCheck = DateTime.fromMillisecondsSinceEpoch(0);

  CajaBusquedaService({ServicioBusquedaDocumento? documentLookupService})
      : _documentLookupService =
            documentLookupService ?? ServicioBusquedaDocumento();

  /// Evalúa si el control de stock está habilitado en configuración remota.
  Future<bool> isStockHabilitado() async {
    final now = DateTime.now();
    if (_stockHabilitadoCache != null &&
        now.difference(_lastStockFlagCheck) < _stockFlagTtl) {
      return _stockHabilitadoCache!;
    }
    try {
      final flag = await ServicioBackend.obtenerStockHabilitado()
          .timeout(const Duration(seconds: 5));
      _stockHabilitadoCache = flag ?? true;
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo leer stock_habilitado; se asume true',
        tag: 'STOCK',
        error: e,
        stackTrace: st,
      );
      _stockHabilitadoCache = true;
    } finally {
      _lastStockFlagCheck = now;
    }
    return _stockHabilitadoCache!;
  }

  /// Retorna true si el producto debe bloquearse por falta de stock.
  Future<bool> bloquearPorStock(Producto product) async {
    final stockHabilitado = await isStockHabilitado();
    if (!stockHabilitado) return false;
    return product.stockStatus.toUpperCase() == 'AGOTADO';
  }

  /// Muestra alerta visual cuando un producto es bloqueado por stock.
  void notificarStockBloqueado(Producto product) {
    RegistroApp.warning('Bloqueado por stock: ${product.id}', tag: 'STOCK');
    scaffoldMessengerKey.currentState?.hideCurrentSnackBar();
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text('Sin stock: ${product.nombre}'),
        backgroundColor: TokensColor.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Busca todos los productos vinculados a un código de barras (local → remoto).
  Future<List<Producto>> buscarPorCodigoAmbiguo(
    String codigo, {
    required bool isOnline,
  }) async {
    final normalized = codigo.trim();
    if (normalized.isEmpty) return [];
    final localResults = await ServicioDbLocal.buscarPorCodigoBarras(normalized);
    if (localResults.isNotEmpty) {
      RegistroApp.debug(
        'Código $normalized → ${localResults.length} producto(s) (local)',
        tag: 'POS',
      );
      return localResults;
    }
    if (isOnline) {
      try {
        final remoteResults =
            await ServicioBackend.buscarPorCodigoRemoto(normalized)
                .timeout(const Duration(seconds: 8));
        if (remoteResults.isNotEmpty) {
          await ServicioDbLocal.upsertProductos(remoteResults);
          RegistroApp.debug(
            'Código $normalized → ${remoteResults.length} producto(s) (remoto)',
            tag: 'POS',
          );
          return remoteResults;
        }
      } catch (e) {
        RegistroApp.warn('Error fetch remoto por código: $normalized',
            tag: 'POS', error: e);
      }
    }
    RegistroApp.debug('Producto no encontrado: $normalized', tag: 'POS');
    return [];
  }

  /// Vincula un código de barras a un producto en la tabla puente local.
  Future<void> vincularCodigo(
    String codigo,
    Producto producto, {
    String? variante,
  }) async {
    await ServicioDbLocal.vincularCodigoLocal(
      codigo,
      producto.id,
      variante: variante,
    );
    RegistroApp.info('[BarcodeLink] VINCULAR: $codigo → ${producto.nombre}',
        tag: 'POS');
  }

  /// Desvincula un código de barras del producto antiguo y lo asocia al nuevo.
  Future<void> corregirVinculo(
    String codigo,
    Producto productoAntiguo,
    Producto productoNuevo, {
    String? variante,
  }) async {
    await ServicioDbLocal.desvincularCodigoLocal(codigo, productoAntiguo.id);
    await ServicioDbLocal.vincularCodigoLocal(
      codigo,
      productoNuevo.id,
      variante: variante,
    );
    RegistroApp.info(
      '[BarcodeLink] CORREGIR: $codigo: ${productoAntiguo.nombre} → ${productoNuevo.nombre}',
      tag: 'POS',
    );
  }

  /// Consulta los datos de un cliente por DNI (8 dígitos) o RUC (11 dígitos).
  Future<Cliente?> consultarDocumentoCliente(String numero) async {
    final normalized = numero.trim();
    if (normalized.length != 8 && normalized.length != 11) return null;
    try {
      final result = await _documentLookupService.lookup(normalized);
      return Cliente(
        documento: normalized,
        nombre: result.nombre,
        direccion: result.direccion,
      );
    } catch (e) {
      RegistroApp.warn('Error buscando documento', tag: 'POS', error: e);
      return null;
    }
  }

  /// Busca productos por texto en SQLite local con fallback a Supabase.
  Future<List<Producto>> buscarProductos(String query) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return [];
    final localResults = await ServicioDbLocal.buscarLocal(normalized);
    if (localResults.isNotEmpty) return localResults;
    try {
      final supabaseResults = await ServicioBackend.buscarProductos(normalized)
          .timeout(const Duration(seconds: 10));
      if (supabaseResults.isNotEmpty) {
        await ServicioDbLocal.upsertProductos(supabaseResults);
      }
      return supabaseResults;
    } on TimeoutException catch (e) {
      RegistroApp.warn('Timeout al buscar productos en Supabase',
          tag: 'POS', error: e);
      _mostrarErrorBusqueda(
          'Servidor lento. Intente de nuevo.', TokensColor.advertencia);
      return [];
    } on SocketException catch (e) {
      RegistroApp.warn('Error de red (SocketException)', tag: 'POS', error: e);
      _mostrarErrorBusqueda('Sin conexión. Buscando en caché local...',
          TokensColor.advertencia);
      return [];
    } catch (e, st) {
      RegistroApp.error('Error inesperado buscando productos',
          tag: 'POS', error: e, stackTrace: st);
      _mostrarErrorBusqueda(
          'Error al buscar productos. Reintente.', TokensColor.error);
      return [];
    }
  }

  void _mostrarErrorBusqueda(String mensaje, Color color) {
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: color),
    );
  }
}
