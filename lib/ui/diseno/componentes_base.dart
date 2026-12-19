import 'package:flutter/material.dart';
import 'tokens.dart';

/// Tarjeta base con superficie, bordes sutiles y padding consistente.
class TarjetaBiPenc extends StatelessWidget {
  /// Contenido interior de la tarjeta.
  final Widget child;

  /// Padding interno opcional (por defecto TokensEspacio.md).
  final EdgeInsetsGeometry? padding;

  /// Borde interactivo o resaltado.
  final Color? colorBorde;

  /// Color de fondo personalizado.
  final Color? colorFondo;

  /// Acción al pulsar la tarjeta.
  final VoidCallback? onTap;

  /// Constructor de la tarjeta estándar.
  const TarjetaBiPenc({
    super.key,
    required this.child,
    this.padding,
    this.colorBorde,
    this.colorFondo,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final decoracion = BoxDecoration(
      color: colorFondo ?? cs.surface,
      borderRadius: TokensRadio.md,
      border: Border.all(
        color: colorBorde ?? cs.outline,
        width: 1.0,
      ),
    );

    final contenido = Padding(
      padding: padding ?? const EdgeInsets.all(TokensEspacio.md),
      child: child,
    );

    if (onTap == null) {
      return Container(decoration: decoracion, child: contenido);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: TokensRadio.md,
      child: Ink(decoration: decoracion, child: contenido),
    );
  }
}

/// Variantes visuales para los botones del sistema BiPenc.
enum VarianteBoton {
  /// Acción principal destacada.
  primario,

  /// Acción secundaria neutral.
  secundario,

  /// Acción de cobro exitoso (Verde).
  exito,

  /// Acción de anulación o peligro (Rojo).
  destructivo,
}

/// Botón accesible con soporte de iconos, feedback táctil y variantes de diseño.
class BotonBiPenc extends StatelessWidget {
  /// Texto del botón.
  final String texto;

  /// Icono opcional que acompaña al texto.
  final IconData? icono;

  /// Acción al pulsar.
  final VoidCallback? onPressed;

  /// Variante de diseño (primario por defecto).
  final VarianteBoton variante;

  /// Indica si está en proceso de carga.
  final bool cargando;

  /// Altura fija para target táctil (por defecto 48px).
  final double altura;

  /// Constructor del botón unificado.
  const BotonBiPenc({
    super.key,
    required this.texto,
    required this.onPressed,
    this.icono,
    this.variante = VarianteBoton.primario,
    this.cargando = false,
    this.altura = 48.0,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final colores = _obtenerColores(cs);
    final estiloTexto = TokensTipografia.subtitulo.copyWith(
      color: colores.texto,
      fontWeight: FontWeight.w600,
    );

    return SizedBox(
      height: altura,
      child: Material(
        color: onPressed == null ? cs.outlineVariant : colores.fondo,
        borderRadius: TokensRadio.sm,
        child: InkWell(
          onTap: cargando ? null : onPressed,
          borderRadius: TokensRadio.sm,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: TokensEspacio.md),
            child: Center(
              child: cargando
                  ? _buildCargando(colores.texto)
                  : _buildContenido(estiloTexto, colores.texto),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCargando(Color color) {
    return SizedBox(
      width: TokensIcono.md,
      height: TokensIcono.md,
      child: CircularProgressIndicator(
        strokeWidth: 2.0,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }

  Widget _buildContenido(TextStyle estilo, Color colorIcono) {
    if (icono == null) {
      return Text(texto, style: estilo);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icono, size: TokensIcono.md, color: colorIcono),
        const SizedBox(width: TokensEspacio.xs),
        Text(texto, style: estilo),
      ],
    );
  }

  ({Color fondo, Color texto}) _obtenerColores(ColorScheme cs) {
    switch (variante) {
      case VarianteBoton.primario:
        return (fondo: cs.primary, texto: cs.onPrimary);
      case VarianteBoton.exito:
        return (fondo: TokensColor.exito, texto: Colors.white);
      case VarianteBoton.destructivo:
        return (fondo: TokensColor.error, texto: Colors.white);
      case VarianteBoton.secundario:
        return (fondo: cs.surfaceContainerHighest, texto: cs.onSurface);
    }
  }
}

/// Insignia (Badge / Chip) para visualización clara de estados operativos y roles.
class InsigniaBiPenc extends StatelessWidget {
  /// Texto a mostrar en la insignia.
  final String texto;

  /// Icono opcional al inicio.
  final IconData? icono;

  /// Color temático de la insignia (TokensColor.primario, exito, etc.).
  final Color color;

  /// Constructor de la insignia.
  const InsigniaBiPenc({
    super.key,
    required this.texto,
    required this.color,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TokensEspacio.xs,
        vertical: TokensEspacio.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: TokensRadio.pildora,
        border: Border.all(
          color: color.withValues(alpha: 0.35),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: TokensIcono.sm, color: color),
            const SizedBox(width: TokensEspacio.xxs),
          ],
          Text(
            texto,
            style: TokensTipografia.etiqueta.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
