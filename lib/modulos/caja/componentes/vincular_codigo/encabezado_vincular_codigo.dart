import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:flutter/material.dart';

/// Encabezado visual de la hoja de vinculación de códigos de barras.
///
/// Muestra el tirador superior, el título según el modo (vincular o corregir)
/// y, cuando corresponde, el aviso del producto que será desvinculado.
class EncabezadoVincularCodigo extends StatelessWidget {
  /// Código de barras que se desea vincular o corregir.
  final String codigoBarras;

  /// Indica si la hoja se abrió para corregir un vínculo existente.
  final bool esModoCorreccion;

  /// Producto actualmente asociado cuando [esModoCorreccion] es verdadero.
  final Producto? productoAntiguo;

  /// Crea el encabezado de la hoja de vinculación de código.
  const EncabezadoVincularCodigo({
    super.key,
    required this.codigoBarras,
    required this.esModoCorreccion,
    this.productoAntiguo,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: cs.outline,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _FilaTituloVinculo(
          codigoBarras: codigoBarras,
          esModoCorreccion: esModoCorreccion,
        ),
        if (esModoCorreccion && productoAntiguo != null) ...[
          const SizedBox(height: 10),
          _BannerDesvincular(nombreProducto: productoAntiguo!.nombre),
        ],
      ],
    );
  }
}

class _FilaTituloVinculo extends StatelessWidget {
  final String codigoBarras;
  final bool esModoCorreccion;

  const _FilaTituloVinculo({
    required this.codigoBarras,
    required this.esModoCorreccion,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            esModoCorreccion ? Icons.edit_attributes : Icons.add_link,
            color: cs.onPrimaryContainer,
            size: 22,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                esModoCorreccion ? 'Corregir Vínculo' : 'Vincular Código',
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Código: "$codigoBarras"',
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BannerDesvincular extends StatelessWidget {
  final String nombreProducto;

  const _BannerDesvincular({required this.nombreProducto});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.link_off, color: cs.error, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Se desvinculará de: "$nombreProducto"',
              style: TextStyle(
                color: cs.onErrorContainer,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
