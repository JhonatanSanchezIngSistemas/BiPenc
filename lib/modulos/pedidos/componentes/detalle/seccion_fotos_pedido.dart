import 'package:flutter/material.dart';

/// Sección de vista previa y captura de fotos de la lista de papel del pedido.
class SeccionFotosPedido extends StatelessWidget {
  /// URLs remotas de las fotos asociadas al pedido.
  final List<String> fotosUrls;

  /// Indica si existe una captura o carga de imagen en curso.
  final bool isUploading;

  /// Texto de estado mostrado mientras se procesa o sube una foto.
  final String progreso;

  /// Acción disparada al presionar el botón de captura.
  final VoidCallback onCapturarFoto;

  /// Crea la sección de galería y botón de captura de fotos.
  const SeccionFotosPedido({
    super.key,
    required this.fotosUrls,
    required this.isUploading,
    required this.progreso,
    required this.onCapturarFoto,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Fotos de Lista de Papel',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (fotosUrls.isEmpty)
          _construirEstadoVacio(scheme)
        else
          _construirGrillaFotos(scheme),
        const SizedBox(height: 16),
        _construirBotonCapturar(scheme),
      ],
    );
  }

  Widget _construirEstadoVacio(ColorScheme scheme) {
    return Center(
      child: Column(
        children: [
          Icon(
            Icons.image_not_supported,
            size: 48,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            'Sin fotos aún',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _construirGrillaFotos(ColorScheme scheme) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 1,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: fotosUrls.length,
      itemBuilder: (ctx, idx) => _construirItemFoto(scheme, fotosUrls[idx]),
    );
  }

  Widget _construirItemFoto(ColorScheme scheme, String url) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url,
        fit: BoxFit.cover,
        loadingBuilder: (ctx, child, progress) => progress == null
            ? child
            : Center(child: CircularProgressIndicator(color: scheme.primary)),
        errorBuilder: (ctx, err, st) => Container(
          color: scheme.surfaceContainerHighest,
          child: Icon(Icons.error, color: scheme.error),
        ),
      ),
    );
  }

  Widget _construirBotonCapturar(ColorScheme scheme) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton.icon(
        onPressed: isUploading ? null : onCapturarFoto,
        icon: isUploading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.onPrimary,
                ),
              )
            : const Icon(Icons.camera_alt),
        label: Text(isUploading ? progreso : 'Capturar Foto'),
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
        ),
      ),
    );
  }
}
