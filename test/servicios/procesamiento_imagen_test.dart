import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:bipenc/servicios/servicio_procesamiento_imagen.dart';

class MockPathProviderPlatform extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  @override
  Future<String?> getTemporaryPath() async => '.';

  @override
  Future<String?> getApplicationDocumentsPath() async => '.';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = MockPathProviderPlatform();

  final servicio = ServicioProcesamientoImagen();

  group('ServicioProcesamientoImagen - BPMN 14', () {
    final temporales = <String>[];

    tearDown(() {
      for (final path in temporales) {
        final f = File(path);
        if (f.existsSync()) {
          f.deleteSync();
        }
      }
      temporales.clear();
    });

    test('Segmentación de fondo: detecta fondo dominante y aísla objeto',
        () async {
      final imgOriginal = img.Image(width: 120, height: 120);
      img.fill(imgOriginal, color: img.ColorRgba8(255, 0, 0, 255)); // Fondo Rojo
      img.fillCircle(imgOriginal,
          x: 60, y: 60, radius: 25, color: img.ColorRgba8(0, 255, 0, 255)); // Verde

      const inputPath = 'test_producto_input.png';
      temporales.add(inputPath);
      await File(inputPath).writeAsBytes(img.encodePng(imgOriginal));

      final recortado = await servicio.recorteFondo(
        inputPath,
        tolerance: 15,
        fondoBlanco: false,
        useMLKit: false,
      );

      expect(recortado, isNotNull);
      temporales.add(recortado!.path);

      final bytesRecortados = await recortado.readAsBytes();
      final dec = img.decodeImage(bytesRecortados);
      expect(dec, isNotNull);

      // Centro permanece verde
      final center = dec!.getPixel(60, 60);
      expect(center.g, greaterThan(200));

      // Esquina tiene alpha = 0 (transparente)
      final corner = dec.getPixel(2, 2);
      expect(corner.a, equals(0));
    });

    test('optimizarProductoWebP: redimensiona a <= 800px y peso < 100 KB',
        () async {
      // Imagen sintética 1200 x 900
      final largeImg = img.Image(width: 1200, height: 900);
      img.fill(largeImg, color: img.ColorRgba8(100, 150, 200, 255));

      const largePath = 'test_large_prod.png';
      temporales.add(largePath);
      await File(largePath).writeAsBytes(img.encodePng(largeImg));

      final optimizado = await servicio.optimizarProductoWebP(
        File(largePath),
        maxDimension: 800,
        maxKiloBytes: 100,
      );

      expect(optimizado.existsSync(), isTrue);
      temporales.add(optimizado.path);

      // Verificar peso < 100 KB
      final fileSize = await optimizado.length();
      expect(fileSize, lessThan(100 * 1024));

      // Verificar dimensiones <= 800
      final optBytes = await optimizado.readAsBytes();
      final decodedOpt = img.decodeImage(optBytes);
      expect(decodedOpt, isNotNull);
      expect(decodedOpt!.width, lessThanOrEqualTo(800));
      expect(decodedOpt.height, lessThanOrEqualTo(800));
    });

    test('Pipeline completo: recorte + optimización WebP para producto',
        () async {
      final itemImg = img.Image(width: 1000, height: 1000);
      img.fill(itemImg, color: img.ColorRgba8(240, 240, 240, 255)); // Fondo claro
      img.fillCircle(itemImg,
          x: 500, y: 500, radius: 200, color: img.ColorRgba8(30, 80, 220, 255));

      const pipeInput = 'test_pipeline_prod.png';
      temporales.add(pipeInput);
      await File(pipeInput).writeAsBytes(img.encodePng(itemImg));

      final recortado = await servicio.recorteFondo(
        pipeInput,
        tolerance: 20,
        fondoBlanco: false,
        useMLKit: false,
      );
      expect(recortado, isNotNull);
      temporales.add(recortado!.path);

      final finalWebP = await servicio.optimizarProductoWebP(recortado);
      expect(finalWebP.existsSync(), isTrue);
      temporales.add(finalWebP.path);

      expect(await finalWebP.length(), lessThan(100 * 1024));
    });
  });
}
