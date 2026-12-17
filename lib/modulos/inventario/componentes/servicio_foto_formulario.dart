import 'dart:io';
import 'dart:math';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:bipenc/servicios/servicio_procesamiento_imagen.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Servicio auxiliar para compresión, segmentación de fondo y persistencia
/// local WebP de fotos capturadas en el formulario de producto.
class ServicioFotoFormulario {
  final ServicioProcesamientoImagen _imageService;

  ServicioFotoFormulario({ServicioProcesamientoImagen? imageService})
      : _imageService = imageService ?? ServicioProcesamientoImagen();

  /// Procesa una imagen capturada y retorna el archivo final WebP junto con
  /// un indicador de si el recorte de fondo fue exitoso.
  Future<({File file, bool exitoRecorte})> procesarImagen(
    XFile captured, {
    Point<int>? touchPoint,
  }) async {
    final compressed = await _imageService.comprimirImagen(captured);
    final inputPath = (compressed ?? captured).path;
    final recortado = await _ejecutarSegmentacion(inputPath, touchPoint);
    final optimizado = await _imageService.optimizarProductoWebP(
      recortado ?? File(inputPath),
      maxDimension: 800,
      maxKiloBytes: 100,
    );
    final finalFile = await _persistirImagenLocal(optimizado);
    _limpiarTemp([if (compressed != null) compressed.path]);
    return (file: finalFile, exitoRecorte: recortado != null);
  }

  Future<File?> _ejecutarSegmentacion(String path, Point<int>? pt) async {
    final ml = await _imageService.recorteFondo(
      path,
      tolerance: 60,
      touchPoint: pt,
      useMLKit: true,
    );
    if (ml != null) return ml;
    return _imageService.recorteFondo(
      path,
      tolerance: 70,
      touchPoint: pt,
      useMLKit: false,
    );
  }

  Future<File> _persistirImagenLocal(File temp) async {
    final docDir = await getApplicationDocumentsDirectory();
    final target =
        '${docDir.path}/prod_${DateTime.now().millisecondsSinceEpoch}.webp';
    return temp.copy(target);
  }

  void _limpiarTemp(List<String> paths) {
    for (final p in paths) {
      try {
        File(p).deleteSync();
      } catch (e, st) {
        RegistroApp.warn(
          'Error eliminando archivo temporal $p',
          tag: 'INVENTORY',
          error: e,
          stackTrace: st,
        );
      }
    }
  }
}
