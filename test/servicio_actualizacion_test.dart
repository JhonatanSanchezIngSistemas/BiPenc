import 'dart:convert';
import 'dart:io';

import 'package:bipenc/servicios/servicio_actualizacion.dart';
import 'package:bipenc/ui/modales/dialogo_actualizacion.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _FakeStreamingClient extends http.BaseClient {
  final List<int> payload;

  _FakeStreamingClient(this.payload);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      Stream<List<int>>.fromIterable([payload]),
      200,
      contentLength: payload.length,
    );
  }
}

void main() {
  late ServicioActualizacion servicio;

  setUp(() {
    servicio = ServicioActualizacion(
      otaEnabled: true,
      strictVerification: true,
      requireHash: true,
    );
  });

  group('Comparación de version_code', () {
    test('detecta actualización disponible con semver y build number mayor', () {
      expect(servicio.isVersionNewer('1.0.6+8', '1.0.7+9'), isTrue);
      expect(servicio.isVersionNewer('1.0.6+8', '1.0.6+9'), isTrue);
      expect(servicio.isVersionNewer('1.0.6+8', '2.0.0+1'), isTrue);
      expect(servicio.isVersionNewer('2.0.0+2026', '2.0.0+27'), isTrue);
      expect(servicio.isVersionNewer('2.0.0+2027', '2.0.28+28'), isTrue);
      expect(servicio.isVersionNewer('8', '9'), isTrue);
      expect(servicio.isVersionNewer('1.0.6+8', '9'), isTrue);
    });

    test('retorna false cuando la app está al día o en versión superior', () {
      expect(servicio.isVersionNewer('1.0.6+8', '1.0.6+8'), isFalse);
      expect(servicio.isVersionNewer('1.0.7+9', '1.0.6+8'), isFalse);
      expect(servicio.isVersionNewer('1.0.6+8', '1.0.6+7'), isFalse);
      expect(servicio.isVersionNewer('9', '9'), isFalse);
      expect(servicio.isVersionNewer('10', '9'), isFalse);
      expect(servicio.isVersionNewer('2.0.0+2027', '2.0.0+27'), isFalse);
    });
  });

  group('Mapeo JSON app_versions y bandera obligatoria', () {
    test('mapea obligatoria: true correctamente desde JSON', () {
      final info = InfoActualizacion.fromJson({
        'version_code': '1.0.7+9',
        'version_name': '1.0.7',
        'url_apk': 'https://cdn.example.com/bipenc-1.0.7.apk',
        'sha256': 'a' * 64,
        'changelog': 'Corrección crítica de caja',
        'obligatoria': true,
      });

      expect(info.versionCode, '1.0.7+9');
      expect(info.versionName, '1.0.7');
      expect(info.obligatoria, isTrue);
      expect(info.sha256, 'a' * 64);
      expect(info.changelog, 'Corrección crítica de caja');
    });

    test('mapea obligatoria: false correctamente desde JSON', () {
      final info = InfoActualizacion.fromJson({
        'version_code': '1.0.7+9',
        'url_apk': 'https://cdn.example.com/bipenc-1.0.7.apk',
        'sha256': 'b' * 64,
        'obligatoria': false,
      });

      expect(info.obligatoria, isFalse);
    });

    test('soporta alias es_critica cuando obligatoria no está presente', () {
      final info = InfoActualizacion.fromJson({
        'version_code': '1.0.8+10',
        'url_apk': 'https://cdn.example.com/bipenc-1.0.8.apk',
        'sha256_apk': 'c' * 64,
        'es_critica': true,
      });

      expect(info.obligatoria, isTrue);
      expect(info.sha256, 'c' * 64);
    });
  });

  group('Verificación estricta SHA-256', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bipenc_ota_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('archivo temporal con hash SHA-256 válido pasa y se conserva', () async {
      final bytes = utf8.encode('fake-valid-apk-binary-payload-v1.0.7');
      final expectedHash = sha256.convert(bytes).toString();
      final apkFile = File('${tempDir.path}/valid.apk');
      await apkFile.writeAsBytes(bytes);

      await servicio.verifyApkSha256(
        file: apkFile,
        expectedSha256: expectedHash.toUpperCase(),
      );

      expect(await apkFile.exists(), isTrue);
    });

    test('archivo temporal con hash alterado lanza OtaIntegrityException y se elimina', () async {
      final bytes = utf8.encode('tampered-apk-binary-payload');
      final wrongHash = sha256.convert(utf8.encode('original-apk-binary-payload')).toString();
      final apkFile = File('${tempDir.path}/tampered.apk');
      await apkFile.writeAsBytes(bytes);

      await expectLater(
        () => servicio.verifyApkSha256(
          file: apkFile,
          expectedSha256: wrongHash,
        ),
        throwsA(isA<OtaIntegrityException>()),
      );

      expect(await apkFile.exists(), isFalse);
    });

    test('downloadAndVerifyApk verifica hash en streaming y reporta progreso', () async {
      final bytes = utf8.encode('streamed-apk-payload-for-bipenc-ota');
      final expectedHash = sha256.convert(bytes).toString();
      final client = _FakeStreamingClient(bytes);
      final progressValues = <double>[];

      final file = await servicio.downloadAndVerifyApk(
        uri: Uri.parse('https://cdn.example.com/bipenc.apk'),
        expectedSha256: expectedHash,
        targetDirectory: tempDir,
        httpClient: client,
        onProgress: progressValues.add,
      );

      expect(await file.exists(), isTrue);
      expect(progressValues, isNotEmpty);
      expect(progressValues.last, 1.0);
    });

    test('downloadAndVerifyApk elimina archivo descargado si SHA-256 no coincide', () async {
      final bytes = utf8.encode('corrupted-download-stream');
      final expectedHash = '0' * 64;
      final client = _FakeStreamingClient(bytes);

      await expectLater(
        () => servicio.downloadAndVerifyApk(
          uri: Uri.parse('https://cdn.example.com/bipenc.apk'),
          expectedSha256: expectedHash,
          targetDirectory: tempDir,
          httpClient: client,
        ),
        throwsA(isA<OtaIntegrityException>()),
      );

      final downloaded = File('${tempDir.path}/bipenc_update.apk');
      expect(await downloaded.exists(), isFalse);
    });
  });

  group('Bloqueo obligatorio en DialogoActualizacion', () {
    testWidgets('oculta botón MÁS TARDE y bloquea PopScope cuando obligatoria == true',
        (tester) async {
      final info = InfoActualizacion(
        versionCode: '1.0.9+11',
        urlApk: 'https://cdn.example.com/bipenc.apk',
        sha256: 'a' * 64,
        changelog: 'Actualización de seguridad',
        obligatoria: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DialogoActualizacion(info: info, servicio: servicio),
          ),
        ),
      );

      expect(find.text('MÁS TARDE'), findsNothing);
      expect(find.text('Instalar'), findsOneWidget);
      final popScope = tester.widget<PopScope>(find.byType(PopScope));
      expect(popScope.canPop, isFalse);
    });

    testWidgets('muestra botón MÁS TARDE y permite cerrar cuando obligatoria == false',
        (tester) async {
      final info = InfoActualizacion(
        versionCode: '1.0.9+11',
        urlApk: 'https://cdn.example.com/bipenc.apk',
        sha256: 'a' * 64,
        changelog: 'Mejoras menores',
        obligatoria: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DialogoActualizacion(info: info, servicio: servicio),
          ),
        ),
      );

      expect(find.text('MÁS TARDE'), findsOneWidget);
      expect(find.text('Instalar'), findsOneWidget);
      final popScope = tester.widget<PopScope>(find.byType(PopScope));
      expect(popScope.canPop, isTrue);
    });
  });
}
