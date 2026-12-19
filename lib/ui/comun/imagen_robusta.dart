import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Un widget robusto para renderizar imágenes de productos.
/// Soporta:
/// 1. Rutas de archivos locales (File).
/// 2. Cadenas en Base64.
/// 3. URLs (si se implementa en el futuro).
/// 4. Fallback a un ícono si todo lo anterior falla o es nulo.
class ImagenRobusta extends StatelessWidget {
  final String? imagePath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final IconData fallbackIcon;

  const ImagenRobusta({
    super.key,
    this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.fallbackIcon = Icons.inventory_2_outlined,
  });

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;

    if (imagePath == null || imagePath!.isEmpty) {
      imageWidget = _buildFallback();
    } else {
      // Intentar determinar si es Base64 o Ruta de Archivo
      if (_isBase64(imagePath!)) {
        try {
          final Uint8List bytes = base64Decode(imagePath!);
          imageWidget = Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            cacheWidth: _memCacheWidth(),
            errorBuilder: (context, error, stackTrace) => _buildFallback(),
          );
        } catch (e, st) {
          RegistroApp.warn(
            'Error decodificando imagen Base64; usando fallback',
            tag: 'IMG',
            error: e,
            stackTrace: st,
          );
          imageWidget = _buildFallback();
        }
      } else {
        final raw = imagePath!.trim();
        final networkUrl = _resolverUrlNube(raw);
        if (networkUrl != null) {
          final memW = _memCacheWidth();
          imageWidget = CachedNetworkImage(
            imageUrl: networkUrl,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: memW,
            maxWidthDiskCache: 800,
            fadeInDuration: const Duration(milliseconds: 140),
            placeholder: (context, url) => _buildPlaceholder(),
            errorWidget: (context, url, error) => _buildFallback(),
          );
        } else {
          final file = File(raw);
          if (file.existsSync()) {
            imageWidget = Image.file(
              file,
              width: width,
              height: height,
              fit: fit,
              cacheWidth: _memCacheWidth(),
              errorBuilder: (context, error, stackTrace) => _buildFallback(),
            );
          } else {
            imageWidget = _buildFallback();
          }
        }
      }
    }

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: imageWidget,
      );
    }

    return imageWidget;
  }

  bool _isBase64(String path) {
    // Una heurística simple para detectar Base64
    // Generalmente no contienen '/' de rutas de archivo al inicio
    // y tienen una longitud considerable sin espacios.
    if (path.contains('/') || path.contains('\\')) {
        if (path.startsWith('http')) return false; // URL
        return false; // Ruta de archivo
    }
    return path.length > 50; // Probablemente base64
  }

  String? _resolverUrlNube(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    if (path.startsWith('/catalogo/') || path.startsWith('catalogo/')) {
      final base = dotenv.env['SUPABASE_URL']?.trim();
      if (base != null && base.isNotEmpty) {
        final rel = path.startsWith('/') ? path.substring(1) : path;
        return '$base/storage/v1/object/public/productos/$rel';
      }
    }
    return null;
  }

  int _memCacheWidth() {
    if (width != null && width!.isFinite && width! > 0) {
      return (width! * 2.5).round().clamp(96, 900);
    }
    return 640;
  }

  Widget _buildPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: TokensColor.fondo,
      alignment: Alignment.center,
      child: Icon(
        Icons.image_outlined,
        color: TokensColor.textoMuted,
        size: (width != null && width!.isFinite) ? (width! * 0.45).clamp(16, 40) : 28,
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      width: width,
      height: height,
      color: TokensColor.primarioContenedor,
      alignment: Alignment.center,
      child: Icon(
        fallbackIcon,
        color: TokensColor.primario,
        size: (width != null && width!.isFinite) ? (width! * 0.5).clamp(16, 48) : 32,
      ),
    );
  }
}
