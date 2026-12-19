import 'package:bipenc/servicios/impresion/impresion_conexion.dart';
import 'package:bipenc/servicios/impresion/impresion_imagen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('generarFranjasLogo 80mm usa margen GS L centrado sin padding 576px',
      () async {
    final imagen = ImpresionImagen(ImpresionConexion());
    final frames = await imagen.generarFranjasLogo(is80mm: true);
    expect(frames, isNotNull);
    expect(frames!.length, greaterThan(2));

    // Primer frame: ESC a 0 + GS L 204 (0xCC, 0x00)
    expect(frames.first, [0x1B, 0x61, 0x00, 0x1D, 0x4C, 0xCC, 0x00]);
    // Último frame: restaura GS L 0 + ESC a 0
    expect(frames.last, [0x1D, 0x4C, 0x00, 0x00, 0x1B, 0x61, 0x00]);

    // Cada franja GS v 0 debe ser <= 420 bytes (ancho 168px = 21 bytes/fila)
    final bands = frames.sublist(1, frames.length - 1);
    for (final band in bands) {
      expect(band.sublist(0, 4), [0x1D, 0x76, 0x30, 0x00]);
      expect(band[4], 21); // 168 / 8 = 21 bytes de ancho
      expect(band.length, lessThanOrEqualTo(420));
    }
  });
}
