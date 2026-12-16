import 'package:flutter/material.dart';

/// Tokens de color oficiales de BiPenc para un tema oscuro de alto contraste y legibilidad.
abstract final class TokensColor {
  /// Fondo principal de la aplicación (Obsidiana corporativa sobria).
  static const Color fondo = Color(0xFF101216);

  /// Superficie para tarjetas, paneles laterales y secciones.
  static const Color superficie = Color(0xFF171A21);

  /// Superficie elevada para modales, menús flotantes y diálogos.
  static const Color superficieElevada = Color(0xFF20242E);

  /// Borde sutil divisorio de componentes.
  static const Color borde = Color(0xFF2A303E);

  /// Borde activo o con foco.
  static const Color bordeFoco = Color(0xFF10B981);

  /// Color de acento primario (Esmeralda corporativo refinado).
  static const Color primario = Color(0xFF10B981);

  /// Fondo con opacidad para elementos activos o seleccionados (15%).
  static const Color primarioContenedor = Color(0x2610B981);

  /// Color de acción de cobro o éxito operativo (Verde Esmeralda).
  static const Color exito = Color(0xFF10B981);

  /// Fondo para insignias de éxito o stock óptimo (15%).
  static const Color exitoContenedor = Color(0x2610B981);

  /// Color de advertencia o stock bajo (Ámbar).
  static const Color advertencia = Color(0xFFF59E0B);

  /// Fondo para insignias de advertencia (15%).
  static const Color advertenciaContenedor = Color(0x26F59E0B);

  /// Color de error, anulación o stock crítico (Rojo Coral).
  static const Color error = Color(0xFFEF4444);

  /// Fondo para insignias de error (15%).
  static const Color errorContenedor = Color(0x26EF4444);

  /// Color informativo (Azul).
  static const Color info = Color(0xFF3B82F6);

  /// Texto principal de alto contraste (Slate 50).
  static const Color textoPrimario = Color(0xFFF8FAFC);

  /// Texto secundario para descripciones y metadata (Slate 400).
  static const Color textoSecundario = Color(0xFF94A3B8);

  /// Texto atenuado para placeholders y deshabilitados (Slate 500).
  static const Color textoMuted = Color(0xFF64748B);
}

/// Escala uniforme de espaciados para layouts, paddings y márgenes.
abstract final class TokensEspacio {
  /// Espaciado mínimo: 4px.
  static const double xxs = 4.0;

  /// Espaciado extra pequeño: 8px.
  static const double xs = 8.0;

  /// Espaciado pequeño: 12px.
  static const double sm = 12.0;

  /// Espaciado medio estándar: 16px.
  static const double md = 16.0;

  /// Espaciado grande: 24px.
  static const double lg = 24.0;

  /// Espaciado extra grande: 32px.
  static const double xl = 32.0;
}

/// Radios de curvatura estándar para bordes de la aplicación.
abstract final class TokensRadio {
  /// Radio pequeño (10px) para botones compactos y chips.
  static const BorderRadius sm = BorderRadius.all(Radius.circular(10.0));

  /// Radio medio (14px) para tarjetas y campos de texto.
  static const BorderRadius md = BorderRadius.all(Radius.circular(14.0));

  /// Radio grande (18px) para modales y paneles flotantes.
  static const BorderRadius lg = BorderRadius.all(Radius.circular(18.0));

  /// Radio tipo píldora (999px) para badges e insignias de estado.
  static const BorderRadius pildora = BorderRadius.all(Radius.circular(999.0));
}

/// Dimensiones estandarizadas para iconos del sistema.
abstract final class TokensIcono {
  /// Icono pequeño para chips y tablas compactas: 16px.
  static const double sm = 16.0;

  /// Icono medio estándar para botones y listas: 20px.
  static const double md = 20.0;

  /// Icono grande para barras de navegación y appbars: 24px.
  static const double lg = 24.0;

  /// Icono extra grande para estados vacíos o modales: 32px.
  static const double xl = 32.0;
}

/// Estilos tipográficos consistentes con proporciones jerárquicas legibles.
abstract final class TokensTipografia {
  /// Título de pantalla principal o totales monetarios gigantes (22px, Bold).
  static const TextStyle display = TextStyle(
    fontSize: 22.0,
    fontWeight: FontWeight.w700,
    color: TokensColor.textoPrimario,
    letterSpacing: -0.5,
  );

  /// Título de sección o tarjeta (18px, SemiBold).
  static const TextStyle titulo = TextStyle(
    fontSize: 18.0,
    fontWeight: FontWeight.w600,
    color: TokensColor.textoPrimario,
    letterSpacing: -0.3,
  );

  /// Subtítulo o nombre de producto destacado (15px, SemiBold).
  static const TextStyle subtitulo = TextStyle(
    fontSize: 15.0,
    fontWeight: FontWeight.w600,
    color: TokensColor.textoPrimario,
  );

  /// Cuerpo principal de texto para listas y tablas (14px, Regular).
  static const TextStyle cuerpo = TextStyle(
    fontSize: 14.0,
    fontWeight: FontWeight.w400,
    color: TokensColor.textoPrimario,
    height: 1.35,
  );

  /// Cuerpo secundario para metadata y descripciones (13px, Regular).
  static const TextStyle cuerpoSecundario = TextStyle(
    fontSize: 13.0,
    fontWeight: FontWeight.w400,
    color: TokensColor.textoSecundario,
    height: 1.3,
  );

  /// Etiquetas, códigos SKU, series y badges (11px, Bold).
  static const TextStyle etiqueta = TextStyle(
    fontSize: 11.0,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
  );
}
