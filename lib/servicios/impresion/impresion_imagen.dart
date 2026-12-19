import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bipenc/utilidades/registro_app.dart';

import 'impresion_conexion.dart';

/// Procesa e imprime logos e imagenes rasterizadas en formato ESC/POS.
class ImpresionImagen {
  /// Crea una instancia asociada al gestor de conexion Bluetooth [_conexion].
  ImpresionImagen(this._conexion);

  final ImpresionConexion _conexion;
  static List<List<int>>? _cachedLogoFrames80;
  static List<List<int>>? _cachedLogoFrames58;

  /// Pre-genera y cachea los bytes ESC/POS del isotipo centrado con `ESC a 1`
  /// en ancho ajustado (sin padding blanco de 576 dots) para no saturar SPP.
  Future<List<int>?> generarBytesLogo(
    Generator generator, {
    required bool is80mm,
  }) async {
    final frames = await generarFranjasLogo(is80mm: is80mm);
    if (frames == null || frames.isEmpty) return null;
    final out = <int>[];
    for (final f in frames) {
      out.addAll(f);
    }
    return out;
  }

  /// Pre-genera franjas atomicas `GS v 0` (16 filas c/u) del isotipo centrado
  /// mediante comando de hardware `ESC a 1` (reduce ~4x el trafico Bluetooth).
  Future<List<List<int>>?> generarFranjasLogo({required bool is80mm}) async {
    final cached = is80mm ? _cachedLogoFrames80 : _cachedLogoFrames58;
    if (cached != null) return cached;

    try {
      final data = await _cargarAssetLogo();
      final src = img.decodeImage(data.buffer.asUint8List());
      if (src == null) return null;

      final cropped = _recortarMargenesVacios(src);
      // Ancho multiplo de 8 sin padding de 576px (evita saturar el buffer Bluetooth SPP).
      // El centrado en papel lo ejecuta la impresora con ESC a 1.
      final logoW = is80mm ? 168 : 136;
      final scaled = img.copyResize(
        cropped,
        width: logoW,
        interpolation: img.Interpolation.average,
      );
      final canvas = img.Image(width: logoW, height: scaled.height);
      img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
      _componerSobreBlanco(canvas, scaled, offsetX: 0);

      final gray = img.grayscale(canvas);
      final bands = empaquetarGsV0Franjas(gray, bandHeight: 16);
      // Centrado por margen izquierdo de hardware (GS L) sin padding 576px:
      // evita saturar Bluetooth SPP y evita doble desplazamiento con ESC a 1.
      final leftMargin = is80mm ? ((576 - logoW) ~/ 2) : ((384 - logoW) ~/ 2);
      final frames = <List<int>>[
        <int>[
          0x1B, 0x61, 0x00,
          0x1D, 0x4C, leftMargin & 0xFF, (leftMargin >> 8) & 0xFF,
        ],
        ...bands,
        <int>[
          0x1D, 0x4C, 0x00, 0x00,
          0x1B, 0x61, 0x00,
        ],
      ];
      if (is80mm) {
        _cachedLogoFrames80 = frames;
      } else {
        _cachedLogoFrames58 = frames;
      }
      return frames;
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo renderizar logo térmico',
        tag: 'BT',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// Carga el logo priorizando `isotipo-leon-termico.png` y registrando fallbacks.
  Future<ByteData> _cargarAssetLogo() async {
    try {
      return await rootBundle.load('assets/logo/isotipo-leon-termico.png');
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo cargar isotipo-leon-termico.png; usando isotipo-leon.png',
        tag: 'BT',
        error: e,
        stackTrace: st,
      );
    }
    try {
      return await rootBundle.load('assets/logo/isotipo-leon.png');
    } catch (e, st) {
      RegistroApp.warn(
        'No se pudo cargar isotipo-leon.png; usando logo.png',
        tag: 'BT',
        error: e,
        stackTrace: st,
      );
    }
    return await rootBundle.load('assets/logo/logo.png');
  }

  /// Convierte un logo a monocromo (dithering Floyd-Steinberg) para ticket termico.
  Future<List<int>?> logoMonocromo(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final src = img.decodeImage(bytes);
      if (src == null) return null;

      final resized = img.copyResize(
        src,
        width: 384,
        interpolation: img.Interpolation.linear,
      );
      final gray = img.grayscale(resized);
      final dithered = _applyDitherOrThreshold(gray);
      return img.encodePng(dithered, level: 6);
    } catch (e, st) {
      RegistroApp.warn(
        'Logo monocromo falló',
        tag: 'BT',
        error: e,
        stackTrace: st,
      );
      return null;
    }
  }

  /// Empaqueta una imagen monocroma en comandos ESC/POS `GS v 0` (`1D 76 30 00`).
  /// Divide en franjas de [bandHeight] filas para proteger el buffer SPP 80 mm.
  static List<int> empaquetarGsV0(img.Image mono, {int bandHeight = 24}) {
    final out = <int>[];
    for (final band in empaquetarGsV0Franjas(mono, bandHeight: bandHeight)) {
      out.addAll(band);
    }
    return out;
  }

  /// Empaqueta una imagen monocroma en una lista de franjas atomicas `GS v 0`.
  /// Cada elemento es un comando completo `GS v 0` listo para enviarse sin cortar.
  static List<List<int>> empaquetarGsV0Franjas(
    img.Image mono, {
    int bandHeight = 16,
  }) {
    final widthBytes = (mono.width + 7) ~/ 8;
    final height = mono.height;
    final safeBand = bandHeight.clamp(8, 64);
    final bands = <List<int>>[];

    for (int yStart = 0; yStart < height; yStart += safeBand) {
      final bh = (yStart + safeBand <= height) ? safeBand : (height - yStart);
      final band = <int>[
        0x1D,
        0x76,
        0x30,
        0x00,
        widthBytes & 0xFF,
        (widthBytes >> 8) & 0xFF,
        bh & 0xFF,
        (bh >> 8) & 0xFF,
      ];
      _empaquetarFranja(
        band,
        mono,
        yStart: yStart,
        bh: bh,
        widthBytes: widthBytes,
      );
      bands.add(band);
    }
    return bands;
  }

  static void _empaquetarFranja(
    List<int> out,
    img.Image mono, {
    required int yStart,
    required int bh,
    required int widthBytes,
  }) {
    for (int y = yStart; y < yStart + bh; y++) {
      for (int bx = 0; bx < widthBytes; bx++) {
        int byteVal = 0;
        for (int bit = 0; bit < 8; bit++) {
          final x = bx * 8 + bit;
          if (x < mono.width) {
            final p = mono.getPixel(x, y);
            if (img.getLuminanceRgb(p.r, p.g, p.b) < 128) {
              byteVal |= (1 << (7 - bit));
            }
          }
        }
        out.add(byteVal);
      }
    }
  }

  img.Image _recortarMargenesVacios(img.Image src) {
    int minX = src.width, minY = src.height, maxX = -1, maxY = -1;
    for (int y = 0; y < src.height; y++) {
      for (int x = 0; x < src.width; x++) {
        final p = src.getPixel(x, y);
        final isBlank = p.a < 20 || (p.r > 245 && p.g > 245 && p.b > 245);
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

  img.Image _applyDitherOrThreshold(img.Image gray) {
    try {
      return img.ditherImage(gray, kernel: img.DitherKernel.floydSteinberg);
    } catch (e, st) {
      RegistroApp.warn(
        'Dither no disponible, aplicando umbral',
        tag: 'BT',
        error: e,
        stackTrace: st,
      );
      final clone = img.Image.from(gray);
      for (int y = 0; y < clone.height; y++) {
        for (int x = 0; x < clone.width; x++) {
          final luma = img.getLuminance(clone.getPixel(x, y));
          final value = luma < 128 ? 0 : 255;
          clone.setPixelRgba(x, y, value, value, value, 255);
        }
      }
      return clone;
    }
  }

  /// Imprime una imagen (ruta local o URL HTTP) en la impresora termica BT.
  Future<bool> imprimirImagenLista(String pathOrUrl) async {
    try {
      if (!await _conexion.ensureConnected()) return false;
      final prefs = await SharedPreferences.getInstance();
      final is80mm =
          (prefs.getString('thermal_paper_size') ?? '80').trim() == '80';
      final bytes = await _leerBytesImagen(pathOrUrl);
      final decoded = img.decodeImage(bytes);
      if (decoded == null) throw Exception('Imagen inválida');

      final resized = img.copyResize(
        decoded,
        width: is80mm ? 576 : 384,
        interpolation: img.Interpolation.average,
      );
      final mono = _applyDitherOrThreshold(img.grayscale(resized));
      final profile = await CapabilityProfile.load();
      final generator =
          Generator(is80mm ? PaperSize.mm80 : PaperSize.mm58, profile);
      final data = <int>[
        ...generator.imageRaster(mono, align: PosAlign.center),
        ...generator.feed(2),
      ];
      return await PrintBluetoothThermal.writeBytes(Uint8List.fromList(data));
    } catch (e, st) {
      RegistroApp.error(
        'Error imprimiendo imagen',
        tag: 'PRINT',
        error: e,
        stackTrace: st,
      );
      return false;
    }
  }

  Future<Uint8List> _leerBytesImagen(String pathOrUrl) async {
    if (!pathOrUrl.startsWith('http')) {
      return File(pathOrUrl).readAsBytes();
    }
    final resp = await http
        .get(Uri.parse(pathOrUrl))
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode != 200) {
      throw Exception(
        'HTTP ${resp.statusCode} al descargar imagen (${resp.reasonPhrase})',
      );
    }
    return resp.bodyBytes;
  }
}
