import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:bipenc/servicios/servicio_impresion.dart';

void main() {
  test('isotipo-leon.png genera GS v 0 centrado en 576px con fondo blanco (0x00)', () {
    final file = File('assets/logo/isotipo-leon.png');
    expect(file.existsSync(), isTrue);

    final src = img.decodeImage(file.readAsBytesSync())!;
    final scaled = img.copyResize(src, width: 216);
    final canvas = img.Image(width: 576, height: scaled.height);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    final offsetX = ((576 - scaled.width) / 2).round();

    for (int y = 0; y < scaled.height; y++) {
      for (int x = 0; x < scaled.width; x++) {
        final p = scaled.getPixel(x, y);
        final a = (p.a / 255.0).clamp(0.0, 1.0);
        final r = (p.r * a + 255 * (1 - a)).round().clamp(0, 255);
        final g = (p.g * a + 255 * (1 - a)).round().clamp(0, 255);
        final b = (p.b * a + 255 * (1 - a)).round().clamp(0, 255);
        canvas.setPixelRgb(offsetX + x, y, r, g, b);
      }
    }

    final mono = img.ditherImage(
      img.grayscale(canvas),
      kernel: img.DitherKernel.floydSteinberg,
    );
    final gsV0 = ServicioImpresion.empaquetarGsV0(mono);

    // Header GS v 0: 1D 76 30 00, xL=72 (576/8), xH=0
    expect(gsV0.sublist(0, 6), [0x1D, 0x76, 0x30, 0x00, 72, 0]);
    // Esquina superior izquierda (margen blanco) debe ser 0x00 (no imprime negro)
    expect(gsV0[8], 0);
    // El centro de la imagen debe contener píxeles negros del león (> 0)
    final bitmap = gsV0.sublist(8);
    expect(bitmap.any((b) => b != 0), isTrue);
  });
}
