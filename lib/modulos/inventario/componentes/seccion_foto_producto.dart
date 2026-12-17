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
                color: TokensColor.superficie,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TokensColor.primario, width: 2),
                image: imageProvider != null
                    ? DecorationImage(image: imageProvider, fit: BoxFit.contain)
                    : null,
              ),
              child: isProcesando
                  ? const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(color: TokensColor.primario),
                        SizedBox(height: 8),
                        Text('Procesando...',
                            style: TextStyle(
                                color: TokensColor.textoSecundario,
                                fontSize: 12)),
                      ],
                    )
                  : imageProvider == null
                      ? const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo,
                                size: 44, color: TokensColor.primario),
                            SizedBox(height: 8),
                            Text('Tocar para foto o archivo',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: TokensColor.textoSecundario,
                                    fontSize: 12)),
                            SizedBox(height: 4),
                            Text('IA: Fondo limpio + WebP <100KB',
                                style: TextStyle(
                                    color: TokensColor.textoMuted,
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
                              color: TokensColor.exitoContenedor,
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
                                        color: TokensColor.exitoTexto,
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
                  onPressed: onReintentarRecorte,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('REINTENTAR RECORTE',
                      style: TextStyle(fontSize: 10)),
                ),
                const Spacer(),
                IconButton(
                  onPressed: onToggleFlash,
                  icon: const Icon(Icons.flash_on,
                      color: TokensColor.dorado, size: 20),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
