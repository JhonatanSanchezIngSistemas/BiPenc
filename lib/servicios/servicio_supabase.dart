import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bipenc/datos/modelos/perfil.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/repositorios/remoto/productos_repository.dart';
import 'package:bipenc/repositorios/remoto/sync_repository.dart';
import 'package:bipenc/repositorios/remoto/usuarios_repository.dart';
import 'package:bipenc/repositorios/remoto/ventas_payload_mapper.dart';
import 'package:bipenc/repositorios/remoto/ventas_repository.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Fachada ligera sobre los repositorios remotos de Supabase.
///
/// Preserva compatibilidad total con los consumidores estáticos existentes y
/// permite inyección de dependencias por constructor o overrides en tests.
class ServicioSupabase {
  ServicioSupabase({
    ProductosRemotoRepository? productosRepo,
    VentasRemotoRepository? ventasRepo,
    SyncRemotoRepository? syncRepo,
    UsuariosRemotoRepository? usuariosRepo,
  })  : productos = productosRepo ?? _defaultProductosRepo,
        ventas = ventasRepo ?? _defaultVentasRepo,
        sync = syncRepo ?? _defaultSyncRepo,
        usuarios = usuariosRepo ?? _defaultUsuariosRepo;

  final ProductosRemotoRepository productos;
  final VentasRemotoRepository ventas;
  final SyncRemotoRepository sync;
  final UsuariosRemotoRepository usuarios;

  @visibleForTesting
  static SupabaseClient? clientOverride;

  @visibleForTesting
  static ProductosRemotoRepository? productosRepoOverride;

  @visibleForTesting
  static VentasRemotoRepository? ventasRepoOverride;

  @visibleForTesting
  static SyncRemotoRepository? syncRepoOverride;

  @visibleForTesting
  static UsuariosRemotoRepository? usuariosRepoOverride;

  static SupabaseClient get client =>
      clientOverride ?? Supabase.instance.client;

  /// Correo electrónico del usuario autenticado actualmente, o cadena vacía.
  static String get emailUsuarioActual => client.auth.currentUser?.email ?? '';

  /// Identificador del usuario autenticado actualmente, o `null` sin sesión.
  static String? get usuarioActualId => client.auth.currentUser?.id;

  static SupabaseClient? get _maybeClient {
    try {
      return clientOverride ?? Supabase.instance.client;
    } catch (e) {
      RegistroApp.debug(
        'Cliente Supabase no disponible: $e',
        tag: 'SUPABASE',
      );
      return null;
    }
  }

  static final ProductosRemotoRepository _defaultProductosRepo =
      SupabaseProductosRepository(clientProvider: () => client);

  static final VentasRemotoRepository _defaultVentasRepo =
      SupabaseVentasRepository(
    clientProvider: () => client,
    maybeClientProvider: () => _maybeClient,
  );

  static final SyncRemotoRepository _defaultSyncRepo = SupabaseSyncRepository(
    clientProvider: () => client,
    ventasRepoProvider: () => _ventasRepo,
  );

  static final UsuariosRemotoRepository _defaultUsuariosRepo =
      SupabaseUsuariosRepository(
    clientProvider: () => client,
    maybeClientProvider: () => _maybeClient,
  );

  static ProductosRemotoRepository get _productosRepo =>
      productosRepoOverride ?? _defaultProductosRepo;

  static VentasRemotoRepository get _ventasRepo =>
      ventasRepoOverride ?? _defaultVentasRepo;

  static SyncRemotoRepository get _syncRepo =>
      syncRepoOverride ?? _defaultSyncRepo;

  static UsuariosRemotoRepository get _usuariosRepo =>
      usuariosRepoOverride ?? _defaultUsuariosRepo;

  // ──────────────────────────────────────────────
  // Cache compartido de documentos (DNI/RUC)
  // ──────────────────────────────────────────────

  static Future<Map<String, dynamic>?> fetchDocumentoCache(
      String numero) async {
    try {
      final res = await client
          .from('document_cache')
          .select('numero, tipo, nombre, direccion, cached_at, expires_at')
          .eq('numero', numero)
          .maybeSingle();
      return res;
    } on PostgrestException catch (e) {
      if (e.code == '42P01') {
        RegistroApp.warning(
          'Tabla document_cache no existe; se omite fetch',
          tag: 'DOC_CACHE',
        );
        return null;
      }
      RegistroApp.error('Error fetchDocumentoCache', tag: 'DOC_CACHE', error: e);
      return null;
    } catch (e) {
      RegistroApp.error('Error fetchDocumentoCache', tag: 'DOC_CACHE', error: e);
      return null;
    }
  }

  static Future<bool> upsertDocumentoCache({
    required String numero,
    required String tipo,
    required String nombre,
    String? direccion,
    required int expiresAtMs,
  }) async {
    try {
      await client.from('document_cache').upsert({
        'numero': numero,
        'tipo': tipo,
        'nombre': nombre,
        'direccion': direccion,
        'cached_at': DateTime.now().millisecondsSinceEpoch,
        'expires_at': expiresAtMs,
      });
      return true;
    } catch (e) {
      RegistroApp.warn(
        'Upsert document_cache falló (best-effort)',
        tag: 'DOC_CACHE',
        error: e,
      );
      return false;
    }
  }

  // ──────────────────────────────────────────────
  // Configuración de empresa y versión mínima
  // ──────────────────────────────────────────────

  static Future<Map<String, dynamic>?> getConfiguracionEmpresa() async {
    try {
      final res = await client
          .from('empresa_config')
          .select(
            'id, ruc, razon_social, nombre_comercial, direccion, '
            'celular, telefono, email, logo_url, moneda, ticket_header, '
            'caja_enabled, igv_rate',
          )
          .eq('id', 1)
          .maybeSingle()
          .timeout(const Duration(seconds: 5));
      if (res != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_empresa_config_v1', jsonEncode(res));
      }
      return res;
    } catch (e) {
      RegistroApp.warn(
        'empresa_config offline, usando caché local',
        tag: 'EMPRESA',
        error: e,
      );
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('cached_empresa_config_v1');
        if (raw != null && raw.isNotEmpty) {
          return Map<String, dynamic>.from(jsonDecode(raw) as Map);
        }
      } catch (e, st) {
        RegistroApp.warn(
          'Error leyendo caché local de empresa_config',
          tag: 'EMPRESA',
          error: e,
          stackTrace: st,
        );
      }
      return null;
    }
  }

  static Future<void> upsertConfiguracionEmpresa(
      Map<String, dynamic> values) async {
    try {
      await client.from('empresa_config').upsert(values..['id'] = 1);
    } catch (e) {
      RegistroApp.error('Error guardando empresa_config', tag: 'EMPRESA', error: e);
    }
  }

  static Future<String?> obtenerVersionMinima() async {
    try {
      final res = await client
          .from('store_config')
          .select('min_version')
          .eq('id', 1)
          .maybeSingle()
          .timeout(const Duration(seconds: 5));
      final minV = res?['min_version']?.toString();
      if (minV != null && minV.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_min_version_v1', minV);
      }
      return minV;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('store_config') && msg.contains('pgrst205')) {
        RegistroApp.warning(
          'Tabla store_config no existe; se omite check de versión',
          tag: 'CONFIG',
        );
      } else {
        RegistroApp.warn('min_version offline, usando caché local', tag: 'CONFIG', error: e);
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        return prefs.getString('cached_min_version_v1');
      } catch (cacheErr, st) {
        RegistroApp.warn(
          'Error leyendo caché local de min_version',
          tag: 'CONFIG',
          error: cacheErr,
          stackTrace: st,
        );
        return null;
      }
    }
  }

  // ──────────────────────────────────────────────
  // Storage — Imágenes
  // ──────────────────────────────────────────────

  static Future<String?> subirImagen(File imageFile) async {
    try {
      final uploadFile = await _prepareUploadFile(imageFile);
      final path =
          '${DateTime.now().millisecondsSinceEpoch}_${p.basename(uploadFile.path)}';
      await client.storage.from('productos').upload(path, uploadFile);
      final publicUrl = client.storage.from('productos').getPublicUrl(path);
      RegistroApp.info('Imagen subida: $publicUrl', tag: 'STORAGE');
      return publicUrl;
    } catch (e) {
      RegistroApp.error('Error subiendo imagen', tag: 'STORAGE', error: e);
      return null;
    }
  }

  /// Elimina una imagen pública de Supabase Storage a partir de su URL.
  static Future<void> eliminarImagenPorUrl(String? publicUrl) async {
    final raw = (publicUrl ?? '').trim();
    if (raw.isEmpty || !raw.contains('/storage/v1/object/public/')) return;
    try {
      final after = raw.split('/storage/v1/object/public/').last;
      final slashIdx = after.indexOf('/');
      if (slashIdx <= 0 || slashIdx >= after.length - 1) return;
      final bucket = after.substring(0, slashIdx);
      final objectPath = Uri.decodeComponent(after.substring(slashIdx + 1));
      await client.storage.from(bucket).remove([objectPath]);
      RegistroApp.info('Imagen eliminada ($bucket): $objectPath', tag: 'STORAGE');
    } catch (e) {
      RegistroApp.warn('No se pudo eliminar imagen anterior', tag: 'STORAGE', error: e);
    }
  }

  static Future<String?> subirAvatarPerfil(File imageFile) async {
    try {
      final uploadFile = await _prepareUploadFile(imageFile);
      final fileName =
          'avatar_${DateTime.now().millisecondsSinceEpoch}_${p.basename(uploadFile.path)}';
      try {
        await client.storage.from('avatars').upload(fileName, uploadFile);
        final publicUrl = client.storage.from('avatars').getPublicUrl(fileName);
        RegistroApp.info('Avatar subido (avatars): $publicUrl', tag: 'STORAGE');
        return publicUrl;
      } on StorageException catch (e) {
        RegistroApp.warn(
          'Bucket avatars no disponible, usando productos/avatars',
          tag: 'STORAGE',
          error: e,
        );
        final legacyPath = 'avatars/$fileName';
        await client.storage.from('productos').upload(legacyPath, uploadFile);
        final publicUrl =
            client.storage.from('productos').getPublicUrl(legacyPath);
        RegistroApp.info('Avatar subido (fallback): $publicUrl', tag: 'STORAGE');
        return publicUrl;
      }
    } catch (e) {
      RegistroApp.error('Error subiendo avatar', tag: 'STORAGE', error: e);
      return null;
    }
  }

  static Future<File> _prepareUploadFile(File file) async {
    try {
      final out = await FlutterImageCompress.compressAndGetFile(
        file.path,
        '${file.path}.tmp.webp',
        quality: 70,
        minWidth: 800,
        minHeight: 800,
        format: CompressFormat.webp,
      );
      if (out != null) return File(out.path);
    } catch (e, st) {
      RegistroApp.warn(
        'Error comprimiendo imagen para subida; se usará archivo original',
        tag: 'STORAGE',
        error: e,
        stackTrace: st,
      );
    }
    return file;
  }

  // ──────────────────────────────────────────────
  // Usuarios y Autenticación (delegados)
  // ──────────────────────────────────────────────

  static Future<Perfil?> obtenerPerfil() => _usuariosRepo.obtenerPerfil();

  static Future<bool?> verificarPinAdmin(String pin) =>
      _usuariosRepo.verificarPinAdmin(pin);

  static Future<bool> actualizarPerfil({
    required String nombre,
    required String apellido,
    required String alias,
    String? avatarUrl,
    DateTime? fechaNacimiento,
    String? telefono,
    bool? perfilCompletado,
  }) =>
      _usuariosRepo.actualizarPerfil(
        nombre: nombre,
        apellido: apellido,
        alias: alias,
        avatarUrl: avatarUrl,
        fechaNacimiento: fechaNacimiento,
        telefono: telefono,
        perfilCompletado: perfilCompletado,
      );

  static Future<String?> cambiarPassword({required String nuevaPassword}) =>
      _usuariosRepo.cambiarPassword(nuevaPassword: nuevaPassword);

  static Future<String?> cambiarEmail({required String nuevoEmail}) =>
      _usuariosRepo.cambiarEmail(nuevoEmail: nuevoEmail);

  static Future<String> obtenerAliasVendedorActual() =>
      _usuariosRepo.obtenerAliasVendedorActual();

  static Future<String?> ensurePerfilConAlias() =>
      _usuariosRepo.ensurePerfilConAlias();

  static Future<Perfil?> crearPerfilDeRecuperacion() =>
      _usuariosRepo.crearPerfilDeRecuperacion();

  static Future<AuthResponse?> iniciarSesion(String email, String password) =>
      _usuariosRepo.iniciarSesion(email, password);

  static Future<void> actualizarPasswordObligatoria(String nuevaPassword) =>
      _usuariosRepo.actualizarPasswordObligatoria(nuevaPassword);

  static Future<bool> desbloquearIpLogin(String ip) =>
      _usuariosRepo.desbloquearIpLogin(ip);

  // ──────────────────────────────────────────────
  // Sincronización (delegada)
  // ──────────────────────────────────────────────

  static Future<bool> sincronizarProductos() =>
      _syncRepo.sincronizarProductos();

  static Future<void> resolverConflictosSync() =>
      _syncRepo.resolverConflictosSync();

  static Future<List<String>> obtenerCategorias() =>
      _productosRepo.obtenerCategorias();

  static Future<void> agregarCategoria(String nombre) =>
      _productosRepo.agregarCategoria(nombre);

  static Future<bool> eliminarCategoriaSiNoEstaEnUso(String nombre) =>
      _productosRepo.eliminarCategoriaSiNoEstaEnUso(nombre);

  @Deprecated('Usa ServicioMonitoreoSupabase.upsertCarritoEnVivo')
  static Future<void> upsertCarritoEnVivo(Map<String, dynamic> payload) =>
      // ignore: deprecated_member_use_from_same_package
      _syncRepo.upsertCarritoEnVivo(payload);

  static Future<int> subirCatalogoLocal() => _syncRepo.subirCatalogoLocal();

  static Future<void> subirVentasPendientes() =>
      _syncRepo.subirVentasPendientes();

  static Future<void> procesarSyncQueue() => _syncRepo.procesarSyncQueue();

  static Future<void> procesarSyncQueueV2() => _syncRepo.procesarSyncQueueV2();

  static Future<(bool ok, String error)> syncAll({
    bool soloProductos = false,
    bool soloVentas = false,
  }) =>
      _syncRepo.syncAll(soloProductos: soloProductos, soloVentas: soloVentas);

  static Future<void> sincronizarDepositos() =>
      _syncRepo.sincronizarDepositos();

  static Future<void> sincronizarStockMultiDeposito() =>
      _syncRepo.sincronizarStockMultiDeposito();

  // ──────────────────────────────────────────────
  // Ventas y Correlativos (delegados)
  // ──────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> fetchVentaItemsSimple({
    String? ventaId,
    String? correlativo,
  }) =>
      _ventasRepo.fetchVentaItemsSimple(
        ventaId: ventaId,
        correlativo: correlativo,
      );

  @visibleForTesting
  static Map<String, dynamic>? nextVentaPayloadForCompatibilityForTest(
    Map<String, dynamic> currentPayload,
    PostgrestException e,
  ) =>
      VentasPayloadMapper.nextVentaPayloadForCompatibility(currentPayload, e);

  static Future<String> generarSiguienteCorrelativo(String alias) =>
      _ventasRepo.generarSiguienteCorrelativo(alias);

  static Future<List<Map<String, dynamic>>> obtenerConfigCorrelativos() =>
      _ventasRepo.obtenerConfigCorrelativos();

  static Future<void> upsertConfigCorrelativo({
    required String tipoDocumento,
    required String serie,
    required int ultimoNumero,
  }) =>
      _ventasRepo.upsertConfigCorrelativo(
        tipoDocumento: tipoDocumento,
        serie: serie,
        ultimoNumero: ultimoNumero,
      );

  static Future<bool> resetVentasProduccion() =>
      _ventasRepo.resetVentasProduccion();

  @visibleForTesting
  static String generarCorrelativoFallbackForTest() =>
      _ventasRepo.generarCorrelativoFallback(alias: 'TEST', motivo: 'unit');

  static Future<Venta?> registrarVenta({
    required List<ItemCarrito> items,
    required double total,
    required String alias,
    required String metodoPago,
    required String tipoDocumento,
    String? dniRuc,
    String? nombreCliente,
  }) =>
      _ventasRepo.registrarVenta(
        items: items,
        total: total,
        alias: alias,
        metodoPago: metodoPago,
        tipoDocumento: tipoDocumento,
        dniRuc: dniRuc,
        nombreCliente: nombreCliente,
      );

  static Future<bool> anularVentaEnNube({
    required String correlativo,
    required String motivo,
    required String aliasUsuario,
  }) =>
      _ventasRepo.anularVentaEnNube(
        correlativo: correlativo,
        motivo: motivo,
        aliasUsuario: aliasUsuario,
      );

  static Future<(bool success, String? docId)> insertarVentaWaterfall(
          Venta venta) =>
      _ventasRepo.insertarVentaWaterfall(venta);

  /// Obtiene el historial global de ventas desde Supabase con sus ítems.
  static Future<List<Map<String, dynamic>>> obtenerHistorialVentasRemoto({
    String? query,
    int limit = 120,
  }) =>
      _ventasRepo.obtenerHistorialVentasRemoto(query: query, limit: limit);

  static Future<bool> tieneConexionRemota() =>
      _ventasRepo.tieneConexionRemota();

  // ──────────────────────────────────────────────
  // Productos (delegados)
  // ──────────────────────────────────────────────

  static Future<bool> upsertProducto(
    Producto p, {
    bool isUpdate = false,
    required String userRol,
    required String userAlias,
  }) =>
      _productosRepo.upsertProducto(
        p,
        isUpdate: isUpdate,
        userRol: userRol,
        userAlias: userAlias,
      );

  static Future<List<Producto>> buscarProductos(String query) =>
      _productosRepo.buscarProductos(query);

  static Future<List<Producto>> buscarPorCodigoRemoto(String codigo) =>
      _productosRepo.buscarPorCodigoRemoto(codigo);

  static Future<DateTime?> obtenerUltimaActualizacionProductos() =>
      _productosRepo.obtenerUltimaActualizacionProductos();

  static Future<bool> vincularCodigoRemoto(
    String codigo,
    String presentacionId, {
    String? descripcion,
  }) =>
      _productosRepo.vincularCodigoRemoto(codigo, presentacionId, descripcion);

  static Future<bool> desvincularCodigoRemoto(
    String codigo,
    String presentacionId,
  ) =>
      _productosRepo.desvincularCodigoRemoto(codigo, presentacionId);

  static Future<List<Producto>> obtenerProductosParaAuditoria() =>
      _productosRepo.obtenerProductosParaAuditoria();

  static Future<bool> aprobarProducto(
    String sku,
    double precioBase,
    double precioMayorista,
  ) =>
      _productosRepo.aprobarProducto(sku, precioBase, precioMayorista);

  static Producto mapToProducto(Map<String, dynamic> data) =>
      _productosRepo.mapToProducto(data);
}
