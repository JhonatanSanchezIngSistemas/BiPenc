import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utilidades/registro_app.dart';

/// Excepción lanzada cuando la verificación criptográfica SHA-256 de un APK OTA falla.
class OtaIntegrityException implements Exception {
  final String message;
  final String? expectedSha256;
  final String? actualSha256;

  /// Crea una excepción de integridad OTA con detalle de hashes.
  const OtaIntegrityException(
    this.message, {
    this.expectedSha256,
    this.actualSha256,
  });

  @override
  String toString() => 'OtaIntegrityException: $message';
}

/// Excepción lanzada cuando falla la descarga HTTP del paquete OTA.
class OtaDownloadException implements Exception {
  final String message;
  final int? statusCode;

  /// Crea una excepción de descarga OTA.
  const OtaDownloadException(this.message, {this.statusCode});

  @override
  String toString() => 'OtaDownloadException: $message';
}

/// Excepción lanzada cuando falla la invocación del instalador nativo Android.
class OtaInstallException implements Exception {
  final String message;

  /// Crea una excepción de instalación OTA.
  const OtaInstallException(this.message);

  @override
  String toString() => 'OtaInstallException: $message';
}

/// Resultado de invocar el instalador nativo de APK en Android.
enum ResultadoInstalacionOta {
  instaladorAbierto,
  permisoRequerido,
}

/// Información inmutable de una versión publicada en `app_versions`.
class InfoActualizacion {
  final String versionCode;
  final String? versionName;
  final String urlApk;
  final String? sha256;
  final String changelog;
  final bool obligatoria;

  /// Crea una instancia de metadatos de actualización OTA.
  const InfoActualizacion({
    required this.versionCode,
    required this.urlApk,
    required this.changelog,
    required this.obligatoria,
    this.versionName,
    this.sha256,
  });

  /// Construye [InfoActualizacion] desde una fila JSON de `app_versions`.
  factory InfoActualizacion.fromJson(Map<String, dynamic> json) {
    final rawSha = (json['sha256'] ?? json['sha256_apk'] ?? '').toString().trim();
    final rawLog =
        (json['changelog'] ?? json['notas_cambio'] ?? json['cambios'] ?? '')
            .toString()
            .trim();
    final rawObligatoria =
        json['obligatoria'] ?? json['es_obligatoria'] ?? json['es_critica'];

    return InfoActualizacion(
      versionCode: (json['version_code'] ?? '').toString().trim(),
      versionName: json['version_name']?.toString().trim(),
      urlApk: (json['url_apk'] ?? '').toString().trim(),
      sha256: rawSha.isEmpty ? null : rawSha,
      changelog: rawLog.isEmpty
          ? 'Mejoras de rendimiento y corrección de errores.'
          : rawLog,
      obligatoria: _parseBool(rawObligatoria),
    );
  }

  /// Etiqueta legible de versión para mostrar en UI.
  String get etiquetaVersion {
    if (versionName != null && versionName!.isNotEmpty) {
      return '$versionName ($versionCode)';
    }
    return versionCode;
  }

  static bool _parseBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value?.toString().toLowerCase().trim() ?? '';
    return text == 'true' || text == '1' || text == 'yes';
  }
}

/// Resultado de la validación previa de una actualización OTA.
class ValidacionActualizacion {
  final List<String> errors;
  final List<String> warnings;
  final Uri? uri;
  final String? sha256;

  /// Indica si la actualización cumple las reglas mínimas de seguridad.
  bool get isValid => errors.isEmpty;

  /// Crea un resultado de validación OTA.
  const ValidacionActualizacion({
    required this.errors,
    required this.warnings,
    required this.uri,
    required this.sha256,
  });
}

/// Servicio encargado de consultar, descargar, verificar por SHA-256 e instalar APKs OTA.
class ServicioActualizacion {
  static const MethodChannel _installerChannel =
      MethodChannel('com.jhonatan.bipenc/ota_installer');
  static const String _apkFileName = 'bipenc_update.apk';
  static final RegExp _sha256Regex = RegExp(r'^[a-f0-9]{64}$');

  final SupabaseClient? _supabaseOverride;
  final bool? _otaEnabledOverride;
  final bool? _strictVerificationOverride;
  final bool? _requireHashOverride;

  /// Crea una instancia de [ServicioActualizacion] con inyección opcional para pruebas.
  ServicioActualizacion({
    SupabaseClient? supabaseClient,
    bool? otaEnabled,
    bool? strictVerification,
    bool? requireHash,
  })  : _supabaseOverride = supabaseClient,
        _otaEnabledOverride = otaEnabled,
        _strictVerificationOverride = strictVerification,
        _requireHashOverride = requireHash;

  SupabaseClient get _supabase => _supabaseOverride ?? Supabase.instance.client;

  /// Indica si las actualizaciones OTA están habilitadas.
  bool get otaEnabled => _otaEnabledOverride ?? _envBool('OTA_ENABLED', true);

  /// Indica si la verificación estricta de URL y hash está activa.
  bool get strictVerification =>
      _strictVerificationOverride ?? _envBool('OTA_STRICT', true);

  /// Indica si el hash SHA-256 es obligatorio para permitir la instalación.
  bool get requireHash =>
      _requireHashOverride ?? _envBool('OTA_REQUIRE_HASH', true);

  /// Obtiene la versión actual de la aplicación desde `package_info_plus`.
  Future<String> getCurrentVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    return '${packageInfo.version}+${packageInfo.buildNumber}';
  }

  /// Consulta en Supabase si existe una versión más reciente disponible.
  Future<InfoActualizacion?> checkForUpdate({String? currentVersionOverride}) async {
    try {
      if (!otaEnabled) return null;
      final currentVersion = currentVersionOverride ?? await getCurrentVersion();
      final response = await _fetchLatestVersionRow();
      if (response == null) return null;

      final info = InfoActualizacion.fromJson(response);
      if (info.versionCode.isEmpty) return null;

      return isVersionNewer(currentVersion, info.versionCode) ? info : null;
    } catch (e, st) {
      RegistroApp.error(
        'Error verificando actualizaciones OTA',
        tag: 'OTA',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// Valida esquema HTTPS, host permitido y formato del SHA-256 de [info].
  ValidacionActualizacion validateUpdate(InfoActualizacion info) {
    final errors = <String>[];
    final warnings = <String>[];
    final uri = _validateUrl(info.urlApk, errors);
    final sha = _validateShaField(info.sha256, errors);

    return ValidacionActualizacion(
      errors: errors,
      warnings: warnings,
      uri: uri,
      sha256: sha,
    );
  }

  /// Compara si [remote] representa una versión superior a [current].
  ///
  /// Soporta formato `X.Y.Z+B` y también códigos numéricos puros (`version_code`).
  bool isVersionNewer(String current, String remote) {
    final curr = current.trim();
    final rem = remote.trim();
    if (rem.isEmpty || curr == rem) return false;

    final currInt = int.tryParse(curr);
    final remInt = int.tryParse(rem);
    if (currInt != null && remInt != null) {
      return remInt > currInt;
    }
    if (remInt != null && curr.contains('+')) {
      final rawBuild = int.tryParse(curr.split('+').last);
      if (rawBuild != null) {
        final currBuild = _normalizarBuildSplitAbi(rawBuild, remInt);
        return remInt > currBuild;
      }
    }
    return _compareSemverAndBuild(curr, rem);
  }

  int _normalizarBuildSplitAbi(int build, int peer) {
    // `--split-per-abi` antepone 1000/2000/3000 al versionCode (ej. 2026 vs 27).
    if (build >= 1000 && peer < 1000) return build % 1000;
    return build;
  }

  /// Descarga el APK a un archivo temporal y verifica su SHA-256 antes de devolverlo.
  Future<File> downloadAndVerifyApk({
    required Uri uri,
    String? expectedSha256,
    void Function(double progress)? onProgress,
    Directory? targetDirectory,
    http.Client? httpClient,
  }) async {
    final normalizedExpected = (expectedSha256 ?? '').trim();
    if (requireHash && normalizedExpected.isEmpty) {
      RegistroApp.error('Actualización OTA rechazada: falta SHA-256', tag: 'OTA');
      throw const OtaIntegrityException('Falta SHA-256 esperado para verificar el APK.');
    }

    final file = await _prepareTempApkFile(targetDirectory);
    final client = httpClient ?? http.Client();
    final throttledProgress = _throttleProgress(onProgress);
    try {
      final actualSha = await _streamDownloadAndHash(
        client: client,
        uri: uri,
        file: file,
        onProgress: throttledProgress,
      );
      if (normalizedExpected.isNotEmpty) {
        await _assertDigestMatchesOrDelete(
          file: file,
          actualSha256: actualSha,
          expectedSha256: normalizedExpected,
        );
      }
      return file;
    } catch (e, st) {
      RegistroApp.error(
        'Fallo en descarga/verificación de APK OTA',
        tag: 'OTA',
        error: e,
        stackTrace: st,
      );
      if (e is! OtaIntegrityException) {
        await _deleteFileSilently(file);
      }
      rethrow;
    } finally {
      if (httpClient == null) client.close();
    }
  }

  /// Calcula el SHA-256 de [file] por streaming y lo verifica contra [expectedSha256].
  ///
  /// Si el hash no coincide o es inválido, elimina [file], registra el error con
  /// [RegistroApp.error] y lanza [OtaIntegrityException].
  Future<void> verifyApkSha256({
    required File file,
    required String expectedSha256,
  }) async {
    final normalizedExpected = expectedSha256.trim().toLowerCase();
    if (!isValidSha256(normalizedExpected)) {
      await _deleteFileSilently(file);
      RegistroApp.error('Formato SHA-256 inválido en metadatos OTA', tag: 'OTA');
      throw OtaIntegrityException(
        'SHA-256 esperado con formato inválido.',
        expectedSha256: normalizedExpected,
      );
    }

    final actualSha = await computeFileSha256(file);
    await _assertDigestMatchesOrDelete(
      file: file,
      actualSha256: actualSha,
      expectedSha256: normalizedExpected,
    );
  }

  /// Calcula el digest SHA-256 hexadecimal en minúsculas de [file] mediante streaming.
  Future<String> computeFileSha256(File file) async {
    final sink = _ColectorHash();
    final input = sha256.startChunkedConversion(sink);
    await for (final chunk in file.openRead()) {
      input.add(chunk);
    }
    input.close();
    final value = sink.value?.toString().toLowerCase() ?? '';
    if (value.isEmpty) {
      throw const OtaIntegrityException('No se pudo calcular el SHA-256 del APK.');
    }
    return value;
  }

  /// Compara dos hashes hexadecimales normalizados en tiempo constante.
  bool constantTimeHexEquals(String a, String b) {
    final left = a.trim().toLowerCase();
    final right = b.trim().toLowerCase();
    if (left.isEmpty || left.length != right.length) return false;

    var diff = 0;
    for (var i = 0; i < left.length; i++) {
      diff |= left.codeUnitAt(i) ^ right.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Valida si [value] tiene formato SHA-256 hexadecimal de 64 caracteres.
  bool isValidSha256(String value) => _sha256Regex.hasMatch(value.trim().toLowerCase());

  /// Dispara el instalador nativo de Android para un APK previamente verificado.
  Future<ResultadoInstalacionOta> installVerifiedApk(File file) async {
    if (!await file.exists()) {
      throw const OtaInstallException('El archivo APK verificado no existe.');
    }
    try {
      final result = await _installerChannel.invokeMethod<String>(
        'installApk',
        {'filePath': file.path},
      );
      if (result == 'PERMISSION_REQUIRED') {
        return ResultadoInstalacionOta.permisoRequerido;
      }
      return ResultadoInstalacionOta.instaladorAbierto;
    } on PlatformException catch (e, st) {
      RegistroApp.error('Error en instalador nativo APK', tag: 'OTA', error: e, stackTrace: st);
      throw OtaInstallException(e.message ?? 'Error al abrir el instalador de Android.');
    }
  }

  Future<Map<String, dynamic>?> _fetchLatestVersionRow() async {
    try {
      return await _supabase
          .from('app_versions')
          .select('id, version_code, version_name, url_apk, sha256, changelog, obligatoria, created_at')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
    } on PostgrestException catch (e, st) {
      RegistroApp.warn(
        'Fallback de consulta app_versions con columna es_critica',
        tag: 'OTA',
        error: e,
        stackTrace: st,
      );
      return _supabase
          .from('app_versions')
          .select('id, version_code, version_name, url_apk, sha256, changelog, es_critica, created_at')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
    }
  }

  Uri? _validateUrl(String rawUrl, List<String> errors) {
    if (rawUrl.isEmpty) {
      errors.add('URL de actualización vacía');
      return null;
    }
    try {
      final uri = Uri.parse(rawUrl);
      if (!uri.hasScheme || uri.scheme != 'https') {
        errors.add('La URL de actualización debe usar HTTPS');
      }
      final allowedHosts = _allowedHosts();
      if (allowedHosts.isNotEmpty && !allowedHosts.contains(uri.host)) {
        errors.add('Host no permitido para actualización');
      }
      return uri;
    } on FormatException catch (e, st) {
      RegistroApp.warn(
        'URL de actualización inválida',
        tag: 'OTA',
        error: e,
        stackTrace: st,
      );
      errors.add('URL de actualización inválida: ${e.message}');
      return null;
    }
  }

  String? _validateShaField(String? rawSha, List<String> errors) {
    final sha = (rawSha ?? '').trim();
    if (requireHash && sha.isEmpty) {
      errors.add('Falta SHA-256 del APK');
      return null;
    }
    if (sha.isNotEmpty && !isValidSha256(sha)) {
      errors.add('SHA-256 con formato inválido');
      return null;
    }
    return sha.isEmpty ? null : sha.toLowerCase();
  }

  bool _compareSemverAndBuild(String current, String remote) {
    try {
      final currentParts = current.split('+');
      final remoteParts = remote.split('+');
      final currentVer = currentParts[0].split('.').map(int.parse).toList();
      final remoteVer = remoteParts[0].split('.').map(int.parse).toList();

      for (var i = 0; i < 3; i++) {
        final c = i < currentVer.length ? currentVer[i] : 0;
        final r = i < remoteVer.length ? remoteVer[i] : 0;
        if (r > c) return true;
        if (c > r) return false;
      }
      if (currentParts.length > 1 && remoteParts.length > 1) {
        final rawCurrBuild = int.parse(currentParts[1]);
        final rawRemBuild = int.parse(remoteParts[1]);
        final currBuild = _normalizarBuildSplitAbi(rawCurrBuild, rawRemBuild);
        final remBuild = _normalizarBuildSplitAbi(rawRemBuild, rawCurrBuild);
        return remBuild > currBuild;
      }
      return false;
    } catch (e, st) {
      // Fallback conservador: ante formato de versión inválido no fuerza actualización.
      RegistroApp.warn(
        'Error comparando versiones OTA ($current vs $remote)',
        tag: 'OTA',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  Future<File> _prepareTempApkFile(Directory? targetDirectory) async {
    final dir = targetDirectory ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, _apkFileName));
    if (await file.exists()) {
      await _deleteFileSilently(file);
    }
    return file;
  }

  void Function(double progress)? _throttleProgress(
    void Function(double progress)? onProgress,
  ) {
    if (onProgress == null) return null;
    final watch = Stopwatch()..start();
    var lastMs = -120;
    return (double progress) {
      final elapsed = watch.elapsedMilliseconds;
      if (progress >= 1.0 || elapsed - lastMs >= 120) {
        lastMs = elapsed;
        onProgress(progress);
      }
    };
  }

  Future<String> _streamDownloadAndHash({
    required http.Client client,
    required Uri uri,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    final response = await client.send(http.Request('GET', uri));
    if (response.statusCode != 200) {
      throw OtaDownloadException(
        'Descarga fallida: HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    final total = response.contentLength ?? -1;
    final digestSink = _ColectorHash();
    final digestInput = sha256.startChunkedConversion(digestSink);
    final fileSink = file.openWrite();
    var received = 0;

    try {
      await for (final chunk in response.stream) {
        fileSink.add(chunk);
        digestInput.add(chunk);
        received += chunk.length;
        if (total > 0 && onProgress != null) {
          onProgress((received / total).clamp(0.0, 1.0));
        }
      }
    } catch (e, st) {
      RegistroApp.error('Error descargando APK OTA', tag: 'OTA', error: e, stackTrace: st);
      throw OtaDownloadException('Error descargando APK: $e');
    } finally {
      await fileSink.close();
      digestInput.close();
    }

    return digestSink.value?.toString().toLowerCase() ?? '';
  }

  Future<void> _assertDigestMatchesOrDelete({
    required File file,
    required String actualSha256,
    required String expectedSha256,
  }) async {
    final normalizedExpected = expectedSha256.trim().toLowerCase();
    final matches = isValidSha256(normalizedExpected) &&
        constantTimeHexEquals(actualSha256, normalizedExpected);
    if (matches) return;

    await _deleteFileSilently(file);
    RegistroApp.error(
      'SHA-256 del APK descargado no coincide. Archivo temporal eliminado.',
      tag: 'OTA',
      error: 'esperado=$normalizedExpected, obtenido=$actualSha256',
    );
    throw OtaIntegrityException(
      'El archivo APK está corrupto o alterado (SHA-256 no coincide).',
      expectedSha256: normalizedExpected,
      actualSha256: actualSha256,
    );
  }

  Future<void> _deleteFileSilently(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo eliminar APK temporal',
        tag: 'OTA',
        error: e,
        stackTrace: st,
      );
    }
  }

  String _envString(String key) {
    final fromDefine = String.fromEnvironment(key);
    if (fromDefine.isNotEmpty) return fromDefine;
    if (!dotenv.isInitialized) return '';
    try {
      return dotenv.env[key] ?? '';
    } catch (e, st) {
      RegistroApp.warn(
        'Error leyendo variable dotenv $key',
        tag: 'OTA',
        error: e,
        stackTrace: st,
      );
      return '';
    }
  }

  bool _envBool(String key, bool fallback) {
    final raw = _envString(key).toLowerCase().trim();
    if (raw.isEmpty) return fallback;
    return raw == '1' || raw == 'true' || raw == 'yes';
  }

  List<String> _allowedHosts() {
    final raw = _envString('OTA_ALLOWLIST').trim();
    if (raw.isEmpty) return const [];
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
}

class _ColectorHash implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}
