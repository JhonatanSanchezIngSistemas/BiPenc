import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:bipenc/utilidades/registro_app.dart';

class ServicioCamara {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  bool _initializing = false;

  /// Inicializa la cámara trasera (por defecto) con una resolución óptima.
  Future<void> initialize() async {
    if (_initializing) return;
    if (!_isCameraSupported()) {
      RegistroApp.warn('Cámara no soportada en esta plataforma.',
          tag: 'CAMARA');
      return;
    }
    try {
      _initializing = true;
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        throw Exception('No se encontraron cámaras disponibles en el dispositivo.');
      }

      // Buscar cámara trasera o usar la primera disponible
      final backCamera = _cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      await _controller?.dispose();
      _controller = null;

      Future<void> initWithPreset(ResolutionPreset preset) async {
        _controller = CameraController(
          backCamera,
          preset,
          enableAudio: false,
        );
        await _controller!.initialize();
      }

      try {
        await initWithPreset(ResolutionPreset.high);
      } on CameraException {
        // Fallback para dispositivos con limitaciones de memoria/cámara.
        await initWithPreset(ResolutionPreset.medium);
      }
    } catch (e) {
      RegistroApp.error('Error inicializando la cámara',
          tag: 'CAMARA', error: e);
      rethrow;
    } finally {
      _initializing = false;
    }
  }

  /// Devuelve el controlador para conectarlo al CameraPreview.
  CameraController? get controller => _controller;

  /// Captura la imagen de alta calidad desde el lente de la cámara.
  Future<XFile?> takePicture() async {
    if (!_isCameraSupported()) return null;
    if (_controller == null || !_controller!.value.isInitialized) {
      try {
        await initialize();
      } catch (e, st) {
        RegistroApp.warn(
          'Error re-inicializando cámara antes de capturar foto',
          tag: 'CAMARA',
          error: e,
          stackTrace: st,
        );
      }
    }

    if (_controller == null || !_controller!.value.isInitialized) {
      RegistroApp.warn('Controlador de cámara no preparado.', tag: 'CAMARA');
      return null;
    }

    if (_controller!.value.isTakingPicture) {
      return null;
    }

    try {
      final XFile picture = await _controller!.takePicture();
      return picture;
    } on CameraException catch (e) {
      RegistroApp.error('Error nativo al capturar fotografía',
          tag: 'CAMARA', error: e);
      return null;
    }
  }

  bool _isCameraSupported() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Alterna el modo de flash entre Auto, Siempre y Apagado.
  Future<void> toggleFlash() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    
    FlashMode nextMode;
    switch (_controller!.value.flashMode) {
      case FlashMode.off: nextMode = FlashMode.auto; break;
      case FlashMode.auto: nextMode = FlashMode.always; break;
      case FlashMode.always: nextMode = FlashMode.off; break;
      default: nextMode = FlashMode.off;
    }
    
    await _controller!.setFlashMode(nextMode);
  }

  FlashMode get currentFlashMode => _controller?.value.flashMode ?? FlashMode.off;

  void dispose() {
    _controller?.dispose();
  }
}
