part of '../servicio_impresion.dart';

mixin _ImpresionImagen on _ConexionImpresion {
  static List<int>? _cachedLogo80;
  static List<int>? _cachedLogo58;

  /// Pre-genera y cachea los bytes ESC/POS del isotipo centrado en 576/384 dots.
  Future<List<int>?> generarBytesLogo(
    Generator generator, {
    required bool is80mm,
  }) async {
    final cached = is80mm ? _cachedLogo80 : _cachedLogo58;
    if (cached != null) return cached;

    try {
      ByteData? data;
      try {
        data = await rootBundle.load('assets/logo/isotipo-leon-termico.png');
      } catch (_) {
        try {
          data = await rootBundle.load('assets/logo/isotipo-leon.png');
        } catch (_) {
          data = await rootBundle.load('assets/logo/logo.png');
        }
      }
      final src = img.decodeImage(data.buffer.asUint8List());
      if (src == null) return null;

      final cropped = _recortarMargenesVacios(src);
      final canvasW = is80mm ? 576 : 384;
      final logoW = is80mm ? 200 : 160;
      final scaled = img.copyResize(cropped,
          width: logoW, interpolation: img.Interpolation.average);
      final canvas = img.Image(width: canvasW, height: scaled.height);
      img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
      final offsetX = ((canvasW - scaled.width) / 2).round();
      _componerSobreBlanco(canvas, scaled, offsetX: offsetX);

      final gray = img.grayscale(canvas);
      final bytes = <int>[0x1B, 0x61, 0x00, ...empaquetarGsV0(gray)];
      if (is80mm) {
        _cachedLogo80 = bytes;
      } else {
        _cachedLogo58 = bytes;
      }
      return bytes;
    } catch (e) {
      RegistroApp.warn('No se pudo renderizar logo térmico: $e', tag: 'BT');
      return null;
    }
  }

  /// Convierte un logo a monocromo (dithering Floyd-Steinberg) para ticket térmico.
  /// Devuelve bytes PNG listos para esc_pos.
  Future<List<int>?> logoMonocromo(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final src = img.decodeImage(bytes);
      if (src == null) return null;

      // Escala a 384px (impresora 58mm) para evitar buffer overflow
      final resized = img.copyResize(src,
          width: 384, interpolation: img.Interpolation.linear);
      final gray = img.grayscale(resized);
      final dithered = _applyDitherOrThreshold(gray);
      return img.encodePng(dithered, level: 6);
    } catch (e) {
      RegistroApp.warn('Logo monocromo falló: $e', tag: 'BT');
      return null;
    }
  }

  /// Empaqueta una imagen monocroma en comandos ESC/POS `GS v 0` (`1D 76 30 00`)
  /// divididos en franjas horizontales de [bandHeight] filas para evitar
  /// desbordamiento del buffer Bluetooth SPP en impresoras térmicas 80mm (`POS E802B`).
  /// Garantiza bit 0 para blanco (>= 128) y bit 1 para negro (< 128).
  static List<int> empaquetarGsV0(img.Image mono, {int bandHeight = 24}) {
    final widthBytes = (mono.width + 7) ~/ 8;
    final height = mono.height;
    final safeBand = bandHeight.clamp(8, 64);
    final out = <int>[];

    for (int yStart = 0; yStart < height; yStart += safeBand) {
      final bh =
          (yStart + safeBand <= height) ? safeBand : (height - yStart);
      out.addAll(<int>[
        0x1D,
        0x76,
        0x30,
        0x00,
        widthBytes & 0xFF,
        (widthBytes >> 8) & 0xFF,
        bh & 0xFF,
        (bh >> 8) & 0xFF,
      ]);

      for (int y = yStart; y < yStart + bh; y++) {
        for (int bx = 0; bx < widthBytes; bx++) {
          int byteVal = 0;
          for (int bit = 0; bit < 8; bit++) {
            final x = bx * 8 + bit;
            if (x < mono.width) {
              final p = mono.getPixel(x, y);
              final lum = img.getLuminanceRgb(p.r, p.g, p.b);
              if (lum < 128) {
                byteVal |= (1 << (7 - bit));
              }
            }
          }
          out.add(byteVal);
        }
      }
    }
    return out;
  }

  /// Recorta márgenes transparentes o casi blancos alrededor del isotipo.
  img.Image _recortarMargenesVacios(img.Image src) {
    int minX = src.width, minY = src.height, maxX = -1, maxY = -1;
    for (int y = 0; y < src.height; y++) {
      for (int x = 0; x < src.width; x++) {
        final p = src.getPixel(x, y);
        final alpha = p.a;
        final isBlank = alpha < 20 || (p.r > 245 && p.g > 245 && p.b > 245);
        if (!isBlank) {
          if (x < minX) minX = x;
          if (y < minY) minY = y;
          if (x > maxX) maxX = x;
          if (y > maxY) maxY = y;
        }
      }
    }
    if (maxX < minX || maxY < minY) return src;
    return img.copyCrop(
      src,
      x: minX,
      y: minY,
      width: (maxX - minX + 1).clamp(1, src.width),
      height: (maxY - minY + 1).clamp(1, src.height),
    );
  }

  /// Mezcla alfa explícita sobre fondo blanco puro `(255, 255, 255)`.
  void _componerSobreBlanco(
    img.Image canvas,
    img.Image logo, {
    required int offsetX,
  }) {
    for (int y = 0; y < logo.height; y++) {
      for (int x = 0; x < logo.width; x++) {
        final p = logo.getPixel(x, y);
        final a = (p.a / 255.0).clamp(0.0, 1.0);
        final r = (p.r * a + 255 * (1 - a)).round().clamp(0, 255);
        final g = (p.g * a + 255 * (1 - a)).round().clamp(0, 255);
        final b = (p.b * a + 255 * (1 - a)).round().clamp(0, 255);
        canvas.setPixelRgb(offsetX + x, y, r, g, b);
      }
    }
  }

  /// Usa dithering de la librería `image` si está disponible; si no, aplica
  /// un simple umbral binario para garantizar compatibilidad hacia atrás.
  img.Image _applyDitherOrThreshold(img.Image gray) {
    try {
      return img.ditherImage(gray, kernel: img.DitherKernel.floydSteinberg);
    } catch (e, st) {
      RegistroApp.warn('Dither no disponible, aplicando umbral',
          tag: 'BT', error: e, stackTrace: st);
      // Fallback robusto: threshold manual a 128
      final clone = img.Image.from(gray);
      for (int y = 0; y < clone.height; y++) {
        for (int x = 0; x < clone.width; x++) {
          final pixel = clone.getPixel(x, y);
          final luma = img.getLuminance(pixel);
          final value = luma < 128 ? 0 : 255;
          clone.setPixelRgba(x, y, value, value, value, 255);
        }
      }
      return clone;
    }
  }

  /// Imprime una imagen (ej. foto de lista) en la térmica BT.
  Future<bool> imprimirImagenLista(String pathOrUrl) async {
    try {
      final conectado = await _ensureConnected();
      if (!conectado) return false;

      final prefs = await SharedPreferences.getInstance();
      final paperSize = (prefs.getString('thermal_paper_size') ?? '80').trim();
      final is80mm = paperSize == '80';
      final maxWidthPx = is80mm ? 576 : 384;

      // Descargar o leer archivo
      final bytes = await (pathOrUrl.startsWith('http')
          ? (() async {
              final resp = await http
                  .get(Uri.parse(pathOrUrl))
                  .timeout(const Duration(seconds: 8));
              if (resp.statusCode != 200) {
                throw Exception(
                    'HTTP ${resp.statusCode} al descargar imagen (${resp.reasonPhrase})');
              }
              return resp.bodyBytes;
            })()
          : File(pathOrUrl).readAsBytes());
      final decoded = img.decodeImage(bytes);
      if (decoded == null) throw Exception('Imagen inválida');

      final resized = img.copyResize(
        decoded,
        width: maxWidthPx,
        interpolation: img.Interpolation.average,
      );
      final gray = img.grayscale(resized);
      final mono = _applyDitherOrThreshold(gray);

      final profile = await CapabilityProfile.load();
      final generator =
          Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
      List<int> data = [];
      data += generator.imageRaster(mono, align: PosAlign.center);
      data += generator.feed(2);

      return await PrintBluetoothThermal.writeBytes(
        Uint8List.fromList(data),
      );
    } catch (e) {
      RegistroApp.error('Error imprimiendo imagen: $e', tag: 'PRINT', error: e);
      return false;
    }
  }
}
