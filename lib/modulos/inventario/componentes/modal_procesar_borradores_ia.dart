import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/servicios/servicio_inventario.dart';
import 'package:bipenc/servicios/servicio_procesamiento_imagen.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Modal para procesamiento en lote de fotos en crudo con IA.
/// Aisla el producto eliminando el fondo y genera WebP optimizado (<100 KB).
class ModalProcesarBorradoresIa extends StatefulWidget {
  final List<Producto> borradores;
  final VoidCallback onCompletado;

  const ModalProcesarBorradoresIa({
    super.key,
    required this.borradores,
    required this.onCompletado,
  });

  @override
  State<ModalProcesarBorradoresIa> createState() => _ModalProcesarBorradoresIaState();
}

class _ModalProcesarBorradoresIaState extends State<ModalProcesarBorradoresIa> {
  final ServicioProcesamientoImagen _imageService = ServicioProcesamientoImagen();
  bool _enProceso = false;
  int _indiceActual = 0;
  int _exitosos = 0;
  String _estadoMensaje = 'Listo para procesar fotos en crudo.';

  @override
  Widget build(BuildContext context) {
    final total = widget.borradores.length;
    final progreso = total > 0 ? (_indiceActual / total).clamp(0.0, 1.0) : 0.0;

    return AlertDialog(
      backgroundColor: TokensColor.superficie,
      title: const Row(
        children: [
          Icon(Icons.auto_awesome, color: TokensColor.dorado),
          SizedBox(width: 8),
          Text('Procesador IA en Lote',
              style: TextStyle(color: TokensColor.textoPrimario, fontSize: 18)),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDescripcion(total),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: _enProceso ? progreso : (_indiceActual > 0 ? 1.0 : 0.0),
              backgroundColor: TokensColor.borde,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(TokensColor.primario),
            ),
            const SizedBox(height: 12),
            _buildMensajeEstado(total),
          ],
        ),
      ),
      actions: _buildAcciones(total),
    );
  }

  Widget _buildDescripcion(int total) {
    return Text(
      'Se aislarán $total prendas eliminando el fondo con IA y optimizándolas a WebP transparente (<100 KB) para catálogo.',
      style: const TextStyle(color: TokensColor.textoSecundario, fontSize: 13),
    );
  }

  Widget _buildMensajeEstado(int total) {
    return Text(
      _enProceso ? 'Procesando $_indiceActual de $total: $_estadoMensaje' : _estadoMensaje,
      style: TextStyle(
        color: _enProceso ? TokensColor.advertencia : TokensColor.primario,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  List<Widget> _buildAcciones(int total) {
    if (_enProceso) {
      return [
        const Padding(
          padding: EdgeInsets.all(8.0),
          child: Text('Procesando...',
              style: TextStyle(color: TokensColor.textoMuted, fontSize: 12)),
        ),
      ];
    }
    return [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cerrar',
            style: TextStyle(color: TokensColor.textoSecundario)),
      ),
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: TokensColor.primario,
          foregroundColor: Colors.white,
        ),
        icon: const Icon(Icons.play_arrow, size: 18),
        label: const Text('Comenzar IA'),
        onPressed: total == 0 ? null : _iniciarProcesamiento,
      ),
    ];
  }

  Future<void> _iniciarProcesamiento() async {
    setState(() {
      _enProceso = true;
      _indiceActual = 0;
      _exitosos = 0;
      _estadoMensaje = 'Iniciando pipeline IA...';
    });

    for (int i = 0; i < widget.borradores.length; i++) {
      final p = widget.borradores[i];
      setState(() {
        _indiceActual = i + 1;
        _estadoMensaje = '${p.skuCode} (${p.nombre})';
      });
      await _procesarPrendaIndividual(p);
    }

    if (mounted) {
      setState(() {
        _enProceso = false;
        _estadoMensaje = 'Completado: $_exitosos de ${widget.borradores.length} prendas optimizadas.';
      });
      widget.onCompletado();
    }
  }

  Future<void> _procesarPrendaIndividual(Producto p) async {
    if (p.imagenPath == null || p.imagenPath!.isEmpty) return;
    try {
      final inputFile = File(p.imagenPath!);
      if (!await inputFile.exists()) return;

      final recortado = await _imageService.recorteFondo(inputFile.path, useMLKit: true);
      final opt = await _imageService.optimizarProductoWebP(
        recortado ?? inputFile,
        maxDimension: 800,
        maxKiloBytes: 100,
      );

      final finalPath = await _guardarImagenPersistente(opt, p.skuCode);
      final actualizado = p.copyWith(imagenPath: finalPath);

      await ServicioDbLocal.upsertProducto(actualizado);
      try {
        await ServicioInventario().saveFullProduct(actualizado);
      } catch (e, st) {
        RegistroApp.warn(
          'Error sincronizando producto procesado IA ${p.skuCode} a remoto',
          tag: 'AI_BATCH',
          error: e,
          stackTrace: st,
        );
      }
      _exitosos++;
    } catch (e) {
      RegistroApp.warning('Fallo procesamiento IA en lote para ${p.skuCode}: $e', tag: 'AI_BATCH');
    }
  }

  Future<String> _guardarImagenPersistente(File temp, String sku) async {
    final docDir = await getApplicationDocumentsDirectory();
    final targetPath = '${docDir.path}/prod_ia_${sku}_${DateTime.now().millisecondsSinceEpoch}.webp';
    final copied = await temp.copy(targetPath);
    return copied.path;
  }
}
