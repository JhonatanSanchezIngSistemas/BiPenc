import 'package:flutter/material.dart';
import '../ui/diseno/tokens.dart';

/// Configuración central del tema visual Light Mode corporativo de BiPenc
/// basado en los tokens oficiales de Figma (`OmniRetail Suite`).
class TemaApp {
  // ── Alias de compatibilidad con código existente ──

  /// Color primario corporativo Navy.
  static const Color primaryTeal = TokensColor.primario;

  /// Fondo principal (canvas) de la aplicación.
  static const Color backgroundDark = TokensColor.fondo;

  /// Superficie base para tarjetas y paneles.
  static const Color surfaceDark = TokensColor.superficie;

  /// Superficie elevada para contenedores secundarios.
  static const Color cardDark = TokensColor.superficieElevada;

  /// Color de error y anulación.
  static const Color errorRed = TokensColor.error;

  /// Tema claro oficial de BiPenc (identidad corporativa Figma).
  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: _esquemaColores(),
        scaffoldBackgroundColor: TokensColor.fondo,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        appBarTheme: _temaAppBar(),
        textTheme: _temaTexto(),
        cardTheme: _temaTarjeta(),
        filledButtonTheme: _temaBotonPrimario(),
        outlinedButtonTheme: _temaBotonSecundario(),
        navigationBarTheme: _temaBarraNavegacion(),
        inputDecorationTheme: _temaInputs(),
        dialogTheme: _temaDialogo(),
        bottomSheetTheme: _temaHojaInferior(),
        dividerTheme: _temaDivisor(),
        chipTheme: _temaChip(),
        tabBarTheme: _temaPestanas(),
        floatingActionButtonTheme: _temaFab(),
      );

  /// Alias compatible hacia [lightTheme] para garantizar consistencia visual.
  static ThemeData get darkTheme => lightTheme;

  /// Generador de decoración de inputs para formularios legados.
  static InputDecoration inputDecoration(String label, {IconData? icon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: icon != null
          ? Icon(icon, color: TokensColor.primario, size: TokensIcono.md)
          : null,
    );
  }

  static ColorScheme _esquemaColores() => const ColorScheme.light(
        primary: TokensColor.primario,
        onPrimary: Colors.white,
        primaryContainer: TokensColor.primarioContenedor,
        onPrimaryContainer: TokensColor.primario,
        secondary: TokensColor.dorado,
        onSecondary: Colors.white,
        secondaryContainer: TokensColor.doradoContenedor,
        onSecondaryContainer: TokensColor.doradoTexto,
        surface: TokensColor.superficie,
        onSurface: TokensColor.textoPrimario,
        onSurfaceVariant: TokensColor.textoSecundario,
        outline: TokensColor.borde,
        error: TokensColor.error,
        onError: Colors.white,
        errorContainer: TokensColor.errorContenedor,
        onErrorContainer: TokensColor.errorTexto,
      );

  static AppBarTheme _temaAppBar() => const AppBarTheme(
        backgroundColor: TokensColor.superficie,
        foregroundColor: TokensColor.textoPrimario,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        titleTextStyle: TokensTipografia.titulo,
        iconTheme: IconThemeData(
          color: TokensColor.textoPrimario,
          size: TokensIcono.lg,
        ),
      );

  static TextTheme _temaTexto() => const TextTheme(
        titleLarge: TokensTipografia.display,
        titleMedium: TokensTipografia.titulo,
        titleSmall: TokensTipografia.subtitulo,
        bodyLarge: TokensTipografia.cuerpo,
        bodyMedium: TokensTipografia.cuerpoSecundario,
        labelLarge: TokensTipografia.etiqueta,
      );

  static CardThemeData _temaTarjeta() => const CardThemeData(
        color: TokensColor.superficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: TokensRadio.md,
          side: BorderSide(color: TokensColor.borde, width: 1.0),
        ),
        margin: EdgeInsets.symmetric(horizontal: 0, vertical: TokensEspacio.xxs),
      );

  static FilledButtonThemeData _temaBotonPrimario() => FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: TokensColor.primario,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: TokensEspacio.md,
            vertical: TokensEspacio.xs,
          ),
          shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
          textStyle: TokensTipografia.subtitulo,
        ),
      );

  static OutlinedButtonThemeData _temaBotonSecundario() =>
      OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: TokensColor.superficie,
          foregroundColor: TokensColor.primario,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: TokensColor.borde),
          shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
          padding: const EdgeInsets.symmetric(
            horizontal: TokensEspacio.md,
            vertical: TokensEspacio.xs,
          ),
          textStyle: TokensTipografia.subtitulo,
        ),
      );

  static NavigationBarThemeData _temaBarraNavegacion() =>
      NavigationBarThemeData(
        backgroundColor: TokensColor.superficie,
        surfaceTintColor: Colors.transparent,
        indicatorColor: TokensColor.primarioContenedor,
        iconTheme: WidgetStateProperty.resolveWith((estados) {
          final activo = estados.contains(WidgetState.selected);
          return IconThemeData(
            color: activo ? TokensColor.primario : TokensColor.textoSecundario,
            size: TokensIcono.lg,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((estados) {
          final activo = estados.contains(WidgetState.selected);
          return TokensTipografia.etiqueta.copyWith(
            color: activo ? TokensColor.primario : TokensColor.textoSecundario,
          );
        }),
      );

  static InputDecorationTheme _temaInputs() => const InputDecorationTheme(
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
      );

  static DialogThemeData _temaDialogo() => const DialogThemeData(
        backgroundColor: TokensColor.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: TokensRadio.lg),
        titleTextStyle: TokensTipografia.titulo,
        contentTextStyle: TokensTipografia.cuerpo,
      );

  static BottomSheetThemeData _temaHojaInferior() => const BottomSheetThemeData(
        backgroundColor: TokensColor.superficie,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
        ),
      );

  static DividerThemeData _temaDivisor() => const DividerThemeData(
        color: TokensColor.borde,
        thickness: 1.0,
        space: 1.0,
      );

  static ChipThemeData _temaChip() => ChipThemeData(
        backgroundColor: TokensColor.superficieElevada,
        selectedColor: TokensColor.primarioContenedor,
        side: const BorderSide(color: TokensColor.borde),
        shape: const RoundedRectangleBorder(borderRadius: TokensRadio.pildora),
        labelStyle: TokensTipografia.etiqueta.copyWith(
          color: TokensColor.textoPrimario,
        ),
      );

  static TabBarThemeData _temaPestanas() => const TabBarThemeData(
        labelColor: TokensColor.primario,
        unselectedLabelColor: TokensColor.textoSecundario,
        indicatorColor: TokensColor.primario,
        dividerColor: TokensColor.borde,
      );

  static FloatingActionButtonThemeData _temaFab() =>
      const FloatingActionButtonThemeData(
        backgroundColor: TokensColor.primario,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: TokensRadio.lg),
      );
}
