import 'dart:async';
import 'dart:io';

import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_foto_pedido.dart';
import 'package:bipenc/servicios/servicio_ocr.dart';
import 'package:bipenc/servicios/servicio_pedidos.dart';
import 'package:bipenc/servicios/servicio_procesamiento_imagen.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

/// Gestiona la captura, procesamiento, subida de fotos y sugerencias OCR.
class GestorFotoOcrPedido {
  /// Servicio de pedidos para subir la foto y actualizar el registro.
  final ServicioPedidos servicioPedidos;

  /// Servicio encargado de escanear y optimizar la fotografía.
  final ServicioFotoPedido servicioFoto;

  /// Servicio OCR local para detectar líneas de texto en la lista.
  final ServicioOcr servicioOcr;

  /// Crea el gestor de captura y OCR con los servicios requeridos.
  const GestorFotoOcrPedido({
    required this.servicioPedidos,
    required this.servicioFoto,
    required this.servicioOcr,
  });

  /// Solicita cámara, procesa y sube la foto del pedido; retorna la URL si sube.
  Future<String?> capturarYSubirFoto({
    required BuildContext context,
    required Pedido orden,
    required bool Function() estaMontado,
    required ValueChanged<bool> onEstadoSubida,
    required ValueChanged<String> onProgreso,
  }) async {
    final permisoOk = await _solicitarPermisoCamara(context, estaMontado);
    if (!permisoOk) return null;

    final temporales = <File>[];
    String? imagenPath;

    try {
      if (!context.mounted) return null;
      final baseInfo = await _obtenerImagenBase(context, estaMontado);
      if (baseInfo == null) return null;

      final (baseFile, desdeScanner) = baseInfo;
      if (estaMontado()) {
        onEstadoSubida(true);
        onProgreso('Limpiando imagen...');
      }

      final processed = await servicioFoto.procesarImagen(
        baseFile: baseFile,
        desdeScanner: desdeScanner,
        onProgreso: (etapa) {
          if (estaMontado()) onProgreso(etapa);
        },
      );
      temporales.addAll(processed.temporales);
      imagenPath = processed.imagenFinal.path;

      if (!context.mounted) return null;
      return await _subirYNotificar(
        context: context,
        orden: orden,
        imagenFile: processed.imagenFinal,
        estaMontado: estaMontado,
        onProgreso: onProgreso,
      );
    } catch (e, stackTrace) {
      RegistroApp.error(
        'Excepción en _capturarYSubirFoto: $e',
        tag: 'CAMERA',
        error: e,
        stackTrace: stackTrace,
      );
      if (estaMontado() && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error inesperado: $e'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
      return null;
    } finally {
      if (estaMontado()) onEstadoSubida(false);
      await _limpiarTemporales(temporales, imagenPath);
    }
  }

  Future<bool> _solicitarPermisoCamara(
    BuildContext context,
    bool Function() estaMontado,
  ) async {
    final permiso = await Permission.camera.request();
    if (permiso.isGranted) return true;

    RegistroApp.warning(
      'Permiso de cámara denegado. Estado: $permiso',
      tag: 'CAMERA',
    );
    if (!estaMontado() || !context.mounted) return false;

    final isPermanentlyDenied = permiso.isPermanentlyDenied;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isPermanentlyDenied
              ? 'Permiso de cámara bloqueado. Ve a Ajustes > Aplicaciones > BiPenc > Permisos para habilitarlo.'
              : 'Necesitamos acceso a la cámara para tomar la foto del pedido.',
        ),
        backgroundColor: TokensColor.advertencia,
        duration: Duration(seconds: isPermanentlyDenied ? 5 : 3),
        action: isPermanentlyDenied
            ? const SnackBarAction(
                label: 'Abrir Ajustes',
                textColor: Colors.white,
                onPressed: openAppSettings,
              )
            : null,
      ),
    );
    return false;
  }

  Future<(File, bool)?> _obtenerImagenBase(
    BuildContext context,
    bool Function() estaMontado,
  ) async {
    RegistroApp.debug(
      'Permiso concedido. Abriendo escáner de documentos...',
      tag: 'CAMERA',
    );
    final escaneada = await servicioFoto.capturarConEscaner();
    if (escaneada != null) return (escaneada, true);

    RegistroApp.debug(
      'Escáner cancelado o falló, usando cámara estándar...',
      tag: 'CAMERA',
    );
    if (estaMontado() && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escáner cancelado, usando cámara normal'),
          backgroundColor: TokensColor.advertencia,
          duration: Duration(seconds: 2),
        ),
      );
    }

    final foto = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 92,
    );
    if (foto == null) {
      RegistroApp.debug('Usuario canceló captura de foto', tag: 'CAMERA');
      return null;
    }
    return (File(foto.path), false);
  }

  Future<String?> _subirYNotificar({
    required BuildContext context,
    required Pedido orden,
    required File imagenFile,
    required bool Function() estaMontado,
    required ValueChanged<String> onProgreso,
  }) async {
    final fileSizeKb = imagenFile.lengthSync() / 1024;
    RegistroApp.debug(
      'Foto lista para upload: ${imagenFile.path} (${fileSizeKb.toStringAsFixed(2)} KB)',
      tag: 'CAMERA',
    );

    unawaited(_sugerirProductosDesdeOcr(context, imagenFile, estaMontado));

    if (estaMontado()) onProgreso('Subiendo...');
    RegistroApp.debug('Iniciando upload de foto a Storage...', tag: 'CAMERA');
    final (success, fotoUrl) = await servicioPedidos.uploadFotoAndUpdate(
      orden.id,
      imagenFile,
    );
    if (!estaMontado() || !context.mounted) return null;

    if (success && fotoUrl != null) {
      RegistroApp.info('Foto subida correctamente: $fotoUrl', tag: 'CAMERA');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto subida exitosamente'),
          backgroundColor: TokensColor.exito,
        ),
      );
      return fotoUrl;
    }

    RegistroApp.error('Upload falló - Service retornó false', tag: 'CAMERA');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Error al subir foto. Intenta de nuevo.'),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
    return null;
  }

  Future<void> _limpiarTemporales(
    List<File> temporales,
    String? imagenPath,
  ) async {
    try {
      for (final f in temporales) {
        if (f.path == imagenPath) continue;
        if (await f.exists()) await f.delete();
      }
    } catch (e, st) {
      RegistroApp.warn(
        'Error limpiando archivos temporales de foto de pedido',
        tag: 'PEDIDOS',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _sugerirProductosDesdeOcr(
    BuildContext context,
    File imagenFile,
    bool Function() estaMontado,
  ) async {
    try {
      final lineas = await _extraerLineasOcr(imagenFile);
      if (lineas.isEmpty || !estaMontado()) return;

      final lista = await _buscarProductosLocales(lineas);
      if (!estaMontado() || lista.isEmpty || !context.mounted) return;
      _mostrarHojaSugerenciasOcr(context, lista);
    } catch (e) {
      RegistroApp.error('OCR local falló: $e', tag: 'OCR');
    }
  }

  Future<List<String>> _extraerLineasOcr(File imagenFile) async {
    List<String> lineas = await servicioOcr.extraerLineas(imagenFile);
    if (lineas.isNotEmpty) return lineas;

    final proc = ServicioProcesamientoImagen();
    final reforzada = await proc.mejorarContraste(
      imagenFile,
      contraste: 1.6,
      brillo: 14,
    );
    if (reforzada == null) return lineas;

    lineas = await servicioOcr.extraerLineas(reforzada);
    try {
      if (await reforzada.exists()) await reforzada.delete();
    } catch (e) {
      RegistroApp.warn(
        'No se pudo limpiar imagen OCR reforzada: $e',
        tag: 'OCR',
      );
    }
    return lineas;
  }

  Future<List<Producto>> _buscarProductosLocales(List<String> lineas) async {
    final hallados = <String, Producto>{};
    for (final linea in lineas.take(15)) {
      final res = await ServicioDbLocal.buscarLocal(linea);
      for (final p in res.take(2)) {
        hallados[p.id] = p;
      }
      if (hallados.length >= 10) break;
    }
    return hallados.values.toList();
  }

  void _mostrarHojaSugerenciasOcr(
    BuildContext context,
    List<Producto> lista,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final sheetScheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sugerencias OCR (local)',
                  style: TextStyle(
                    color: sheetScheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ...lista.take(6).map(
                      (p) => ListTile(
                        dense: true,
                        title: Text(
                          p.nombre,
                          style: TextStyle(color: sheetScheme.onSurface),
                        ),
                        subtitle: Text(
                          [p.marca, p.skuCode]
                              .where((e) => e.isNotEmpty)
                              .join(' • '),
                          style: TextStyle(color: sheetScheme.onSurfaceVariant),
                        ),
                      ),
                    ),
                if (lista.length > 6)
                  Text(
                    '+${lista.length - 6} más…',
                    style: TextStyle(color: sheetScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
