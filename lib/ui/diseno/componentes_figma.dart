import 'package:flutter/material.dart';
import 'tokens.dart';

/// Variantes visuales oficiales de [BotonFigma] según Figma (`2:152`).
enum EstiloBotonFigma {
  /// Acción principal Navy (`#001F5B`) con texto blanco.
  primario,
  /// Acción secundaria blanca con texto Navy y borde `#E2E8F0`.
  secundario,
  /// Acción de cobro o confirmación positiva (`#16A34A`) con texto blanco.
  cobro,
  /// Acción destructiva o anulación (`#FEE2E2`) con texto `#991B1B`.
  peligro,
}

/// Tonos semánticos disponibles para [EtiquetaFigma].
enum TonoEtiquetaFigma {
  /// Tono neutro sobre superficie elevada.
  neutro,
  /// Tono de marca corporativa en dorado.
  marca,
  /// Tono de éxito o estado aceptado.
  exito,
  /// Tono de advertencia o pendiente.
  aviso,
  /// Tono de error o anulación.
  error,
  /// Tono informativo.
  info,
  /// Tono de elemento activo o seleccionado.
  activo,
}

/// Estados fiscales soportados por [BadgeEstadoSunat].
enum EstadoSunatBadge {
  /// Comprobante aceptado por SUNAT.
  aceptado,
  /// Comprobante pendiente de envío o validación.
  pendiente,
  /// Comprobante anulado o rechazado.
  anulado,
}

/// Botón corporativo reutilizable con variantes exactas del Design System Figma.
class BotonFigma extends StatelessWidget {
  /// Texto visible dentro del botón.
  final String texto;
  /// Callback al presionar; `null` deshabilita el botón.
  final VoidCallback? onPressed;
  /// Variante visual del botón.
  final EstiloBotonFigma estilo;
  /// Icono opcional mostrado antes del texto.
  final IconData? icono;
  /// Muestra un indicador de carga en lugar del contenido cuando es `true`.
  final bool cargando;
  /// Expande el botón al ancho disponible cuando es `true`.
  final bool expandir;

  /// Crea un [BotonFigma] con el [estilo] especificado.
  const BotonFigma({
    super.key,
    required this.texto,
    required this.onPressed,
    this.estilo = EstiloBotonFigma.primario,
    this.icono,
    this.cargando = false,
    this.expandir = false,
  });

  @override
  Widget build(BuildContext context) {
    final (fondo, frente, borde) = _colores();
    final boton = FilledButton(
      onPressed: cargando ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: fondo,
        foregroundColor: frente,
        side: borde != null ? BorderSide(color: borde) : BorderSide.none,
        shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
        minimumSize: Size(expandir ? double.infinity : 48, 48),
      ),
      child: _contenido(frente),
    );
    return expandir ? SizedBox(width: double.infinity, child: boton) : boton;
  }

  (Color, Color, Color?) _colores() => switch (estilo) {
        EstiloBotonFigma.primario => (TokensColor.primario, Colors.white, null),
        EstiloBotonFigma.secundario => (TokensColor.superficie, TokensColor.primario, TokensColor.borde),
        EstiloBotonFigma.cobro => (TokensColor.exito, Colors.white, null),
        EstiloBotonFigma.peligro => (TokensColor.errorContenedor, TokensColor.errorTexto, null),
      };

  Widget _contenido(Color frente) {
    if (cargando) {
      return SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: frente),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icono != null) ...[
          Icon(icono, size: TokensIcono.md, color: frente),
          const SizedBox(width: TokensEspacio.xs),
        ],
        Flexible(child: Text(texto, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

/// Etiqueta tipo píldora para estados, categorías y metadatos visuales.
class EtiquetaFigma extends StatelessWidget {
  /// Texto breve mostrado dentro de la etiqueta.
  final String texto;
  /// Tono semántico que define fondo y color de texto.
  final TonoEtiquetaFigma tono;
  /// Icono opcional mostrado antes del texto.
  final IconData? icono;

  /// Crea una [EtiquetaFigma] con el [tono] indicado.
  const EtiquetaFigma({super.key, required this.texto, this.tono = TonoEtiquetaFigma.neutro, this.icono});

  @override
  Widget build(BuildContext context) {
    final (fondo, frente, borde) = _paleta();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: TokensEspacio.xs, vertical: TokensEspacio.xxs),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: TokensRadio.pildora,
        border: borde != null ? Border.all(color: borde) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: TokensIcono.sm, color: frente),
            const SizedBox(width: TokensEspacio.xxs),
          ],
          Text(texto, style: TokensTipografia.etiqueta.copyWith(color: frente)),
        ],
      ),
    );
  }

  (Color, Color, Color?) _paleta() => switch (tono) {
        TonoEtiquetaFigma.neutro => (TokensColor.superficieElevada, TokensColor.textoSecundario, TokensColor.borde),
        TonoEtiquetaFigma.marca => (TokensColor.doradoContenedor, TokensColor.doradoTexto, null),
        TonoEtiquetaFigma.exito => (TokensColor.exitoContenedor, TokensColor.exitoTexto, null),
        TonoEtiquetaFigma.aviso => (TokensColor.advertenciaContenedor, TokensColor.advertenciaTexto, null),
        TonoEtiquetaFigma.error => (TokensColor.errorContenedor, TokensColor.errorTexto, null),
        TonoEtiquetaFigma.info => (TokensColor.infoContenedor, TokensColor.info, null),
        TonoEtiquetaFigma.activo => (TokensColor.primarioContenedor, TokensColor.primario, null),
      };
}

/// Badge fiscal SUNAT con punto indicador de color y etiqueta de estado.
class BadgeEstadoSunat extends StatelessWidget {
  /// Estado SUNAT a representar visualmente.
  final EstadoSunatBadge estado;
  /// Texto personalizado opcional; si es `null` usa el nombre estándar.
  final String? texto;

  /// Crea un [BadgeEstadoSunat] para el [estado] indicado.
  const BadgeEstadoSunat({super.key, required this.estado, this.texto});

  @override
  Widget build(BuildContext context) {
    final (fondo, punto, textoColor, defecto) = _config();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: TokensRadio.pildora),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: punto, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(texto ?? defecto, style: TokensTipografia.etiqueta.copyWith(color: textoColor)),
        ],
      ),
    );
  }

  (Color, Color, Color, String) _config() => switch (estado) {
        EstadoSunatBadge.aceptado => (TokensColor.exitoContenedor, TokensColor.exito, TokensColor.exitoTexto, 'Aceptado'),
        EstadoSunatBadge.pendiente => (TokensColor.advertenciaContenedor, TokensColor.advertencia, TokensColor.advertenciaTexto, 'Pendiente'),
        EstadoSunatBadge.anulado => (TokensColor.errorContenedor, TokensColor.error, TokensColor.errorTexto, 'Anulado'),
      };
}

/// Encabezado estándar para hojas inferiores con tirador, título y cierre.
class EncabezadoHojaInferior extends StatelessWidget {
  /// Título principal de la hoja inferior.
  final String titulo;
  /// Acción al pulsar cerrar; por defecto ejecuta `Navigator.maybePop`.
  final VoidCallback? onCerrar;

  /// Crea un [EncabezadoHojaInferior] con [titulo] y botón de cierre.
  const EncabezadoHojaInferior({super.key, required this.titulo, this.onCerrar});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: TokensEspacio.xs),
          Container(
            width: 36,
            height: 4,
            decoration: const BoxDecoration(color: TokensColor.borde, borderRadius: TokensRadio.pildora),
          ),
          _barraTitulo(context),
          const Divider(),
        ],
      );

  Widget _barraTitulo(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(TokensEspacio.md, TokensEspacio.sm, TokensEspacio.xs, TokensEspacio.xs),
        child: Row(
          children: [
            Expanded(child: Text(titulo, style: TokensTipografia.titulo)),
            IconButton(
              tooltip: 'Cerrar',
              icon: const Icon(Icons.close, color: TokensColor.textoSecundario),
              onPressed: onCerrar ?? () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      );
}
