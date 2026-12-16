import 'package:flutter/material.dart';
import '../ui/diseno/tokens.dart';

/// Configuración central del tema visual de BiPenc fundamentado en tokens estrictos.
class TemaApp {
  // ── Alias de compatibilidad con código existente ──
  /// Color primario de acento.
  static const Color primaryTeal = TokensColor.primario;

  /// Fondo oscuro principal.
  static const Color backgroundDark = TokensColor.fondo;

  /// Fondo de superficie para tarjetas y paneles.
  static const Color surfaceDark = TokensColor.superficie;

  /// Fondo para tarjetas elevadas.
  static const Color cardDark = TokensColor.superficieElevada;

  /// Color de error.
  static const Color errorRed = TokensColor.error;

  /// Tema claro (apunta a darkTheme para garantizar modo oscuro premium uniforme).
  static ThemeData get lightTheme => darkTheme;

  /// Tema oscuro oficial de BiPenc.
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: TokensColor.primario,
        brightness: Brightness.dark,
        primary: TokensColor.primario,
        secondary: TokensColor.primario,
        surface: TokensColor.superficie,
        error: TokensColor.error,
      ),
      scaffoldBackgroundColor: TokensColor.fondo,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      appBarTheme: const AppBarTheme(
        backgroundColor: TokensColor.fondo,
        foregroundColor: TokensColor.textoPrimario,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: TokensTipografia.titulo,
        iconTheme: IconThemeData(
          color: TokensColor.textoPrimario,
          size: TokensIcono.lg,
        ),
      ),
      textTheme: const TextTheme(
        titleLarge: TokensTipografia.display,
        titleMedium: TokensTipografia.titulo,
        titleSmall: TokensTipografia.subtitulo,
        bodyLarge: TokensTipografia.cuerpo,
        bodyMedium: TokensTipografia.cuerpoSecundario,
        labelLarge: TokensTipografia.etiqueta,
      ),
      cardTheme: const CardThemeData(
        color: TokensColor.superficie,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: TokensRadio.md,
          side: BorderSide(color: TokensColor.borde, width: 1.0),
        ),
        margin: EdgeInsets.symmetric(
          horizontal: 0,
          vertical: TokensEspacio.xxs,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: TokensColor.primario,
          foregroundColor: Colors.black,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: TokensEspacio.md,
            vertical: TokensEspacio.xs,
          ),
          shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
          textStyle: TokensTipografia.subtitulo,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: TokensColor.textoPrimario,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: TokensColor.borde),
          shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
          padding: const EdgeInsets.symmetric(
            horizontal: TokensEspacio.md,
            vertical: TokensEspacio.xs,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: TokensColor.superficie,
        indicatorColor: TokensColor.primarioContenedor,
        labelTextStyle: WidgetStateProperty.all(
          TokensTipografia.etiqueta.copyWith(color: TokensColor.textoSecundario),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: TokensColor.superficie,
        labelStyle: TextStyle(color: TokensColor.textoSecundario),
        hintStyle: TextStyle(color: TokensColor.textoMuted),
        contentPadding: EdgeInsets.symmetric(
          horizontal: TokensEspacio.md,
          vertical: TokensEspacio.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: TokensRadio.md,
          borderSide: BorderSide(color: TokensColor.borde),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: TokensRadio.md,
          borderSide: BorderSide(color: TokensColor.borde),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: TokensRadio.md,
          borderSide: BorderSide(color: TokensColor.bordeFoco, width: 1.5),
        ),
      ),
    );
  }

  /// Generador de decoración de inputs para consistencia en formularios legados.
  static InputDecoration inputDecoration(String label, {IconData? icon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: icon != null
          ? Icon(icon, color: TokensColor.primario, size: TokensIcono.md)
          : null,
    );
  }
}
