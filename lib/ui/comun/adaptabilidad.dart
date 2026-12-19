import 'package:flutter/material.dart';
import '../diseno/tokens.dart';

/// Puntos de corte para diseño adaptativo y responsivo.
enum PuntoQuiebre {
  /// Pantallas compactas (<600dp) como smartphones.
  movil,

  /// Pantallas intermedias (600dp - 899dp) como tablets o plegables.
  tablet,

  /// Pantallas amplias (>=900dp) como laptops o monitores de escritorio.
  escritorio,
}

/// Extension sobre [BuildContext] para consulta rapida de puntos de quiebre.
extension ContextoAdaptabilidad on BuildContext {
  /// Obtiene el ancho actual del espacio disponible de la ventana.
  double get anchoPantalla => MediaQuery.sizeOf(this).width;

  /// Retorna el [PuntoQuiebre] correspondiente al ancho de la ventana.
  PuntoQuiebre get puntoQuiebre {
    final ancho = anchoPantalla;
    if (ancho < 600) return PuntoQuiebre.movil;
    if (ancho < 900) return PuntoQuiebre.tablet;
    return PuntoQuiebre.escritorio;
  }

  /// Indica si la pantalla es movil (<600dp).
  bool get esMovil => puntoQuiebre == PuntoQuiebre.movil;

  /// Indica si la pantalla es tablet (600dp - 899dp).
  bool get esTablet => puntoQuiebre == PuntoQuiebre.tablet;

  /// Indica si la pantalla es escritorio (>=900dp).
  bool get esEscritorio => puntoQuiebre == PuntoQuiebre.escritorio;

  /// Indica si la pantalla es ancha (>=600dp, sea tablet o escritorio).
  bool get esPantallaAncha => anchoPantalla >= 600;
}

/// Constantes y tokens de diseño responsivo y accesibilidad táctil.
abstract final class TokensDiseno {
  /// Altura mínima recomendada para targets táctiles en móvil (WCAG / Material).
  static const double minTouchTarget = 48.0;

  /// Altura para botones primarios de acción a una mano en smartphones.
  static const double botonAccionMovil = 56.0;

  /// Color primario institucional (Azul Cobalto).
  static const Color azulCobalto = TokensColor.azulCobalto;

  /// Color de acción exitosa / cobro (Verde Esmeralda).
  static const Color verdeEsmeralda = TokensColor.exito;

  /// Color de advertencia / contingencia fiscal (Ámbar).
  static const Color ambarAlerta = TokensColor.advertencia;

  /// Color de error o stock crítico (Rojo Coral).
  static const Color rojoCoral = TokensColor.error;

  /// Fondo oscuro principal.
  static const Color fondoOscuro = TokensColor.fondo;
}

/// Widget constructor adaptativo segun el espacio disponible otorgado por el padre.
class LayoutAdaptativo extends StatelessWidget {
  /// Constructor para vista movil obligatoria con builders opcionales.
  const LayoutAdaptativo({
    super.key,
    required this.movil,
    this.tablet,
    this.escritorio,
  });

  /// Constructor para vista movil (<600dp).
  final Widget Function(BuildContext context) movil;

  /// Constructor para vista tablet (600dp - 899dp).
  final Widget Function(BuildContext context)? tablet;

  /// Constructor para vista escritorio (>=900dp).
  final Widget Function(BuildContext context)? escritorio;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final ancho = constraints.maxWidth;
        if (ancho >= 900 && escritorio != null) {
          return escritorio!(context);
        }
        if (ancho >= 600) {
          if (tablet != null) return tablet!(context);
          if (escritorio != null) return escritorio!(context);
        }
        return movil(context);
      },
    );
  }
}
