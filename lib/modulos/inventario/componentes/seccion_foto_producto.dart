import 'dart:io';
import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

class SeccionFotoProducto extends StatelessWidget {
  final File? imagenLocal;
  final String? imagenUrl;
  final bool isProcesando;
  final VoidCallback? onTomarFoto;
  final VoidCallback? onReintentarRecorte;
  final VoidCallback? onToggleFlash;

  const SeccionFotoProducto({
    super.key,
    required this.imagenLocal,
    required this.imagenUrl,
    required this.isProcesando,
    required this.onTomarFoto,
    required this.onReintentarRecorte,
    required this.onToggleFlash,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ImageProvider? imageProvider = imagenLocal != null
        ? FileImage(imagenLocal!)
        : (imagenUrl != null && imagenUrl!.startsWith('http'))
            ? NetworkImage(imagenUrl!)
            : null;

    return Column(
      children: [
        Center(
          child: GestureDetector(
            onTap: isProcesando ? null : onTomarFoto,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.primary, width: 2),
                image: imageProvider != null
                    ? DecorationImage(image: imageProvider, fit: BoxFit.contain)
                    : null,
              ),
              child: isProcesando
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(color: cs.primary),
                        const SizedBox(height: 8),
                        Text('Procesando...',
                            style: TextStyle(
                                color: cs.onSurfaceVariant, fontSize: 12)),
                      ],
                    )
                  : imageProvider == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo,
                                size: 44, color: cs.primary),
                            const SizedBox(height: 8),
                            Text('Tocar para foto o archivo',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: cs.onSurfaceVariant, fontSize: 12)),
                            const SizedBox(height: 4),
                            Text('IA: Fondo limpio + WebP <100KB',
                                style: TextStyle(
                                    color: cs.onSurfaceVariant
                                        .withValues(alpha: 0.7),
                                    fontSize: 10)),
                          ],
                        )
                      : Align(
                          alignment: Alignment.bottomRight,
                          child: Container(
                            margin: const EdgeInsets.all(8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: TokensColor.exito.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: TokensColor.exito),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle,
                                    color: TokensColor.exito, size: 14),
                                SizedBox(width: 4),
                                Text('WebP',
                                    style: TextStyle(
                                        color: TokensColor.exito,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ),
            ),
          ),
        ),
        if (imagenLocal != null && !isProcesando)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: onReintentarRecorte,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('REINTENTAR RECORTE',
                      style: TextStyle(fontSize: 10)),
                ),
                const Spacer(),
                IconButton(
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: onToggleFlash,
                  icon: const Icon(Icons.flash_on,
                      color: TokensColor.advertencia, size: 20),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
