import 'package:flutter/material.dart';

/// Tokens de color oficiales de BiPenc para el tema Light Mode corporativo
/// (OmniRetail Suite / Exclusividades Jean Claudio).
abstract final class TokensColor {
  /// Fondo principal (canvas) de la aplicación (`#F5F7FB`).
  static const Color fondo = Color(0xFFF5F7FB);

  /// Superficie base para tarjetas, modales y paneles (`#FFFFFF`).
  static const Color superficie = Color(0xFFFFFFFF);

  /// Superficie elevada sutil para bloques secundarios y encabezados (`#F8FAFC`).
  static const Color superficieElevada = Color(0xFFF8FAFC);

  /// Borde estándar divisorio de componentes (`#E2E8F0`).
  static const Color borde = Color(0xFFE2E8F0);

  /// Borde activo o con foco de teclado (`#001F5B`).
  static const Color bordeFoco = Color(0xFF001F5B);

  /// Color primario corporativo Navy (`#001F5B`).
  static const Color primario = Color(0xFF001F5B);

  /// Estado presionado del color primario Navy (`#001540`).
  static const Color primarioPresionado = Color(0xFF001540);

  /// Contenedor suave para elementos activos o seleccionados (`#EAF0FA`).
  static const Color primarioContenedor = Color(0xFFEAF0FA);

  /// Color de marca y acento dorado corporativo (`#C89B3C`).
  static const Color dorado = Color(0xFFC89B3C);

  /// Texto de alto contraste sobre contenedor dorado (`#74541B`).
  static const Color doradoTexto = Color(0xFF74541B);

  /// Fondo suave para insignias o destaques de marca (`#FBF6EA`).
  static const Color doradoContenedor = Color(0xFFFBF6EA);

  /// Color de cobro y éxito operativo (`#16A34A`).
  static const Color exito = Color(0xFF16A34A);

  /// Texto de alto contraste sobre contenedor de éxito (`#166534`).
  static const Color exitoTexto = Color(0xFF166534);

  /// Fondo suave para insignias de éxito o estado aceptado (`#DCFCE7`).
  static const Color exitoContenedor = Color(0xFFDCFCE7);

  /// Color de advertencia o estado pendiente (`#D97706`).
  static const Color advertencia = Color(0xFFD97706);

  /// Texto de alto contraste sobre contenedor de advertencia (`#854D0E`).
  static const Color advertenciaTexto = Color(0xFF854D0E);

  /// Fondo suave para insignias de advertencia o pendiente (`#FEF3C7`).
  static const Color advertenciaContenedor = Color(0xFFFEF3C7);

  /// Color de error, anulación o acción destructiva (`#DC2626`).
  static const Color error = Color(0xFFDC2626);

  /// Texto de alto contraste sobre contenedor de error (`#991B1B`).
  static const Color errorTexto = Color(0xFF991B1B);

  /// Fondo suave para insignias de error o botón peligro (`#FEE2E2`).
  static const Color errorContenedor = Color(0xFFFEE2E2);

  /// Color informativo de alto contraste (`#075985`).
  static const Color info = Color(0xFF075985);

  /// Fondo suave para insignias informativas (`#E0F2FE`).
  static const Color infoContenedor = Color(0xFFE0F2FE);

  /// Texto principal de alto contraste (`#0F172A`).
  static const Color textoPrimario = Color(0xFF0F172A);

  /// Texto secundario para descripciones y metadata (`#475569`).
  static const Color textoSecundario = Color(0xFF475569);

  /// Texto atenuado para placeholders y elementos deshabilitados (`#64748B`).
  static const Color textoMuted = Color(0xFF64748B);

  /// Fondo oscuro neutro para pantallas de error fatal / despacho (`#0F0F1A`).
  static const Color fondoCriticoOscuro = Color(0xFF0F0F1A);

  /// Azul marino profundo para tarjetas hero e insignias destacadas (`#0F2B46`).
  static const Color navyProfundo = Color(0xFF0F2B46);

  /// Texto claro sobre fondo corporativo Navy (`#CEDBF1`).
  static const Color textoSobreNavy = Color(0xFFCEDBF1);

  /// Barra inactiva sobre fondo corporativo Navy (`#345080`).
  static const Color barraInactivaNavy = Color(0xFF345080);

  /// Azul cobalto de apoyo corporativo (`#1E3A8A`).
  static const Color azulCobalto = Color(0xFF1E3A8A);

  /// Paleta base oficial de Dark Mode (`TemaApp.darkTheme`).
  /// Fondo principal (canvas) en tema oscuro (`#0B1120`).
  static const Color fondoOscuro = Color(0xFF0B1120);

  /// Superficie base para tarjetas, modales y paneles en oscuro (`#151C2C`).
  static const Color superficieOscuro = Color(0xFF151C2C);

  /// Superficie elevada secundaria en oscuro (`#1E293B`).
  static const Color superficieElevadaOscuro = Color(0xFF1E293B);

  /// Color primario corporativo en tema oscuro (`#3B82F6`).
  static const Color primarioOscuro = Color(0xFF3B82F6);

  /// Contenedor primario en tema oscuro (`#1E3A5F`).
  static const Color primarioContenedorOscuro = Color(0xFF1E3A5F);

  /// Contenedor secundario/dorado en tema oscuro (`#3B2F14`).
  static const Color doradoContenedorOscuro = Color(0xFF3B2F14);

  /// Borde estándar divisorio en tema oscuro (`#2A344A`).
  static const Color bordeOscuro = Color(0xFF2A344A);

  /// Texto principal de alto contraste en tema oscuro (`#F8FAFC`).
  static const Color textoPrimarioOscuro = Color(0xFFF8FAFC);

  /// Texto secundario para descripciones y metadata en oscuro (`#94A3B8`).
  static const Color textoSecundarioOscuro = Color(0xFF94A3B8);

  /// Contenedor de error profundo usado por `ColorScheme.errorContainer` oscuro (`#450A0A`).
  static const Color errorContenedorTemaOscuro = Color(0xFF450A0A);

  /// Texto de error suave usado por `ColorScheme.onErrorContainer` oscuro (`#FECACA`).
  static const Color errorTextoSuaveOscuro = Color(0xFFFECACA);

  /// Variantes semánticas de alto contraste para Dark Mode.
  static const Color exitoOscuro = Color(0xFF4ADE80);
  static const Color exitoSolidoOscuro = Color(0xFF15803D);
  static const Color exitoTextoOscuro = Color(0xFF86EFAC);
  static const Color exitoContenedorOscuro = Color(0xFF14532D);

  static const Color advertenciaOscuro = Color(0xFFFBBF24);
  static const Color advertenciaSolidoOscuro = Color(0xFFB45309);
  static const Color advertenciaTextoOscuro = Color(0xFFFDE68A);
  static const Color advertenciaAcentoOscuro = Color(0xFFFCD34D);
  static const Color advertenciaContenedorOscuro = Color(0xFF78350F);

  static const Color errorOscuro = Color(0xFFF87171);
  static const Color errorSolidoOscuro = Color(0xFFB91C1C);
  static const Color errorTextoOscuro = Color(0xFFFCA5A5);
  static const Color errorContenedorOscuro = Color(0xFF7F1D1D);

  static const Color infoOscuro = Color(0xFF60A5FA);
  static const Color infoTextoOscuro = Color(0xFF93C5FD);

  /// Retorna color de éxito adaptado a tema claro u oscuro.
  static Color exitoPara(bool isDark) => isDark ? exitoOscuro : exito;

  /// Retorna fondo sólido de éxito (snackbars/botones) adaptado al tema.
  static Color exitoSolidoPara(bool isDark) =>
      isDark ? exitoSolidoOscuro : exito;

  /// Retorna texto legible de éxito sobre contenedor según el tema.
  static Color exitoTextoPara(bool isDark) =>
      isDark ? exitoTextoOscuro : exitoTexto;

  /// Retorna fondo contenedor de éxito según el tema.
  static Color exitoContenedorPara(bool isDark) =>
      isDark ? exitoContenedorOscuro : exitoContenedor;

  /// Retorna color de advertencia adaptado a tema claro u oscuro.
  static Color advertenciaPara(bool isDark) =>
      isDark ? advertenciaOscuro : advertencia;

  /// Retorna fondo sólido de advertencia (snackbars/botones) según el tema.
  static Color advertenciaSolidoPara(bool isDark) =>
      isDark ? advertenciaSolidoOscuro : advertencia;

  /// Retorna texto legible de advertencia sobre contenedor según el tema.
  static Color advertenciaTextoPara(bool isDark) =>
      isDark ? advertenciaTextoOscuro : advertenciaTexto;

  /// Retorna acento brillante de advertencia para iconos/etiquetas en oscuro.
  static Color advertenciaAcentoPara(bool isDark) =>
      isDark ? advertenciaAcentoOscuro : advertenciaTexto;

  /// Retorna fondo contenedor de advertencia según el tema.
  static Color advertenciaContenedorPara(bool isDark) =>
      isDark ? advertenciaContenedorOscuro : advertenciaContenedor;

  /// Retorna color de error adaptado a tema claro u oscuro.
  static Color errorPara(bool isDark) => isDark ? errorOscuro : error;

  /// Retorna fondo sólido de error (snackbars/botones) según el tema.
  static Color errorSolidoPara(bool isDark) =>
      isDark ? errorSolidoOscuro : error;

  /// Retorna texto legible de error sobre contenedor según el tema.
  static Color errorTextoPara(bool isDark) =>
      isDark ? errorTextoOscuro : errorTexto;

  /// Retorna fondo contenedor de error según el tema.
  static Color errorContenedorPara(bool isDark) =>
      isDark ? errorContenedorOscuro : errorContenedor;

  /// Retorna color informativo adaptado al tema.
  static Color infoPara(bool isDark) => isDark ? infoOscuro : info;

  /// Retorna texto/icono informativo suave adaptado al tema.
  static Color infoTextoPara(bool isDark) =>
      isDark ? infoTextoOscuro : info;

  /// Retorna texto dorado legible adaptado al tema.
  static Color doradoTextoPara(bool isDark) =>
      isDark ? advertenciaTextoOscuro : doradoTexto;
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

/// Radios de curvatura estándar extraídos del Design System Figma.
abstract final class TokensRadio {
  /// Radio extra pequeño (8px) para badges compactos e inputs densos.
  static const BorderRadius xs = BorderRadius.all(Radius.circular(8.0));

  /// Radio pequeño (10px) para botones y controles interactivos.
  static const BorderRadius sm = BorderRadius.all(Radius.circular(10.0));

  /// Radio medio (12px) para tarjetas y campos de texto.
  static const BorderRadius md = BorderRadius.all(Radius.circular(12.0));

  /// Radio grande (16px) para modales, diálogos y contenedores destacados.
  static const BorderRadius lg = BorderRadius.all(Radius.circular(16.0));

  /// Radio extra grande (24px) para hojas inferiores y paneles principales.
  static const BorderRadius xl = BorderRadius.all(Radius.circular(24.0));

  /// Radio tipo píldora (999px) para chips, etiquetas y badges de estado.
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

  /// Etiquetas, códigos SKU, series y badges (11px, SemiBold).
  static const TextStyle etiqueta = TextStyle(
    fontSize: 11.0,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
  );
}
