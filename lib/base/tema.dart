import 'package:flutter/material.dart';
import '../ui/diseno/tokens.dart';

/// Configuración central del tema visual corporativo de BiPenc (Light y Dark)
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

  static const _PaletaTema _paletaClara = _PaletaTema(
    brightness: Brightness.light,
    fondo: TokensColor.fondo,
    superficie: TokensColor.superficie,
    superficieElevada: TokensColor.superficieElevada,
    primario: TokensColor.primario,
    onPrimary: Colors.white,
    primarioContenedor: TokensColor.primarioContenedor,
    onPrimaryContainer: TokensColor.primario,
    secundario: TokensColor.dorado,
    onSecondary: Colors.white,
    secundarioContenedor: TokensColor.doradoContenedor,
    onSecondaryContainer: TokensColor.doradoTexto,
    borde: TokensColor.borde,
    bordeFoco: TokensColor.bordeFoco,
    textoPrimario: TokensColor.textoPrimario,
    textoSecundario: TokensColor.textoSecundario,
    textoMuted: TokensColor.textoMuted,
    error: TokensColor.error,
    onError: Colors.white,
    errorContenedor: TokensColor.errorContenedor,
    onErrorContainer: TokensColor.errorTexto,
  );

  static const _PaletaTema _paletaOscura = _PaletaTema(
    brightness: Brightness.dark,
    fondo: TokensColor.fondoOscuro,
    superficie: TokensColor.superficieOscuro,
    superficieElevada: TokensColor.superficieElevadaOscuro,
    primario: TokensColor.primarioOscuro,
    onPrimary: TokensColor.textoPrimarioOscuro,
    primarioContenedor: TokensColor.primarioContenedorOscuro,
    onPrimaryContainer: TokensColor.infoTextoOscuro,
    secundario: TokensColor.dorado,
    onSecondary: TokensColor.fondoOscuro,
    secundarioContenedor: TokensColor.doradoContenedorOscuro,
    onSecondaryContainer: TokensColor.advertenciaTextoOscuro,
    borde: TokensColor.bordeOscuro,
    bordeFoco: TokensColor.infoOscuro,
    textoPrimario: TokensColor.textoPrimarioOscuro,
    textoSecundario: TokensColor.textoSecundarioOscuro,
    textoMuted: TokensColor.textoMuted,
    error: TokensColor.errorOscuro,
    onError: TokensColor.fondoOscuro,
    errorContenedor: TokensColor.errorContenedorTemaOscuro,
    onErrorContainer: TokensColor.errorTextoSuaveOscuro,
  );

  /// Tema claro oficial de BiPenc (identidad corporativa Figma).
  static ThemeData get lightTheme => _construirTema(_paletaClara);

  /// Tema oscuro corporativo de BiPenc con alto contraste y legibilidad.
  static ThemeData get darkTheme => _construirTema(_paletaOscura);

  /// Generador de decoración de inputs para formularios legados.
  static InputDecoration inputDecoration(String label, {IconData? icon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: icon != null
          ? Icon(icon, color: TokensColor.primario, size: TokensIcono.md)
          : null,
    );
  }

  static ThemeData _construirTema(_PaletaTema p) => ThemeData(
        useMaterial3: true,
        brightness: p.brightness,
        colorScheme: _esquemaColores(p),
        scaffoldBackgroundColor: p.fondo,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        appBarTheme: _temaAppBar(p),
        textTheme: _temaTexto(p),
        cardTheme: _temaTarjeta(p),
        filledButtonTheme: _temaBotonPrimario(p),
        outlinedButtonTheme: _temaBotonSecundario(p),
        navigationBarTheme: _temaBarraNavegacion(p),
        inputDecorationTheme: _temaInputs(p),
        dialogTheme: _temaDialogo(p),
        bottomSheetTheme: _temaHojaInferior(p),
        dividerTheme: _temaDivisor(p),
        chipTheme: _temaChip(p),
        tabBarTheme: _temaPestanas(p),
        floatingActionButtonTheme: _temaFab(p),
      );

  static ColorScheme _esquemaColores(_PaletaTema p) => ColorScheme(
        brightness: p.brightness,
        primary: p.primario,
        onPrimary: p.onPrimary,
        primaryContainer: p.primarioContenedor,
        onPrimaryContainer: p.onPrimaryContainer,
        secondary: p.secundario,
        onSecondary: p.onSecondary,
        secondaryContainer: p.secundarioContenedor,
        onSecondaryContainer: p.onSecondaryContainer,
        surface: p.superficie,
        onSurface: p.textoPrimario,
        onSurfaceVariant: p.textoSecundario,
        outline: p.borde,
        error: p.error,
        onError: p.onError,
        errorContainer: p.errorContenedor,
        onErrorContainer: p.onErrorContainer,
      );

  static AppBarTheme _temaAppBar(_PaletaTema p) => AppBarTheme(
        backgroundColor: p.superficie,
        foregroundColor: p.textoPrimario,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        titleTextStyle: TokensTipografia.titulo.copyWith(color: p.textoPrimario),
        iconTheme: IconThemeData(color: p.textoPrimario, size: TokensIcono.lg),
      );

  static TextTheme _temaTexto(_PaletaTema p) => TextTheme(
        titleLarge: TokensTipografia.display.copyWith(color: p.textoPrimario),
        titleMedium: TokensTipografia.titulo.copyWith(color: p.textoPrimario),
        titleSmall: TokensTipografia.subtitulo.copyWith(color: p.textoPrimario),
        bodyLarge: TokensTipografia.cuerpo.copyWith(color: p.textoPrimario),
        bodyMedium: TokensTipografia.cuerpoSecundario
            .copyWith(color: p.textoSecundario),
        labelLarge: TokensTipografia.etiqueta.copyWith(color: p.textoPrimario),
      );

  static CardThemeData _temaTarjeta(_PaletaTema p) => CardThemeData(
        color: p.superficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: TokensRadio.md,
          side: BorderSide(color: p.borde, width: 1.0),
        ),
        margin:
            const EdgeInsets.symmetric(horizontal: 0, vertical: TokensEspacio.xxs),
      );

  static FilledButtonThemeData _temaBotonPrimario(_PaletaTema p) =>
      FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primario,
          foregroundColor: p.onPrimary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: TokensEspacio.md,
            vertical: TokensEspacio.xs,
          ),
          shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
          textStyle: TokensTipografia.subtitulo,
        ),
      );

  static OutlinedButtonThemeData _temaBotonSecundario(_PaletaTema p) =>
      OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: p.superficie,
          foregroundColor:
              p.brightness == Brightness.dark ? p.onPrimaryContainer : p.primario,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: p.borde),
          shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
          padding: const EdgeInsets.symmetric(
            horizontal: TokensEspacio.md,
            vertical: TokensEspacio.xs,
          ),
          textStyle: TokensTipografia.subtitulo,
        ),
      );

  static NavigationBarThemeData _temaBarraNavegacion(_PaletaTema p) {
    final colorActivo =
        p.brightness == Brightness.dark ? p.onPrimaryContainer : p.primario;
    return NavigationBarThemeData(
      backgroundColor: p.superficie,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.primarioContenedor,
      iconTheme: WidgetStateProperty.resolveWith((estados) {
        final activo = estados.contains(WidgetState.selected);
        return IconThemeData(
          color: activo ? colorActivo : p.textoSecundario,
          size: TokensIcono.lg,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((estados) {
        final activo = estados.contains(WidgetState.selected);
        return TokensTipografia.etiqueta.copyWith(
          color: activo ? colorActivo : p.textoSecundario,
        );
      }),
    );
  }

  static InputDecorationTheme _temaInputs(_PaletaTema p) => InputDecorationTheme(
        filled: true,
        fillColor: p.superficie,
        labelStyle: TextStyle(color: p.textoSecundario),
        hintStyle: TextStyle(color: p.textoMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: TokensEspacio.md,
          vertical: TokensEspacio.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: TokensRadio.md,
          borderSide: BorderSide(color: p.borde),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: TokensRadio.md,
          borderSide: BorderSide(color: p.borde),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: TokensRadio.md,
          borderSide: BorderSide(color: p.bordeFoco, width: 1.5),
        ),
      );

  static DialogThemeData _temaDialogo(_PaletaTema p) => DialogThemeData(
        backgroundColor: p.superficie,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: TokensRadio.lg),
        titleTextStyle: TokensTipografia.titulo.copyWith(color: p.textoPrimario),
        contentTextStyle:
            TokensTipografia.cuerpo.copyWith(color: p.textoPrimario),
      );

  static BottomSheetThemeData _temaHojaInferior(_PaletaTema p) =>
      BottomSheetThemeData(
        backgroundColor: p.superficie,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
        ),
      );

  static DividerThemeData _temaDivisor(_PaletaTema p) => DividerThemeData(
        color: p.borde,
        thickness: 1.0,
        space: 1.0,
      );

  static ChipThemeData _temaChip(_PaletaTema p) => ChipThemeData(
        backgroundColor: p.superficieElevada,
        selectedColor: p.primarioContenedor,
        side: BorderSide(color: p.borde),
        shape: const RoundedRectangleBorder(borderRadius: TokensRadio.pildora),
        labelStyle: TokensTipografia.etiqueta.copyWith(color: p.textoPrimario),
      );

  static TabBarThemeData _temaPestanas(_PaletaTema p) {
    final colorActivo =
        p.brightness == Brightness.dark ? p.onPrimaryContainer : p.primario;
    return TabBarThemeData(
      labelColor: colorActivo,
      unselectedLabelColor: p.textoSecundario,
      indicatorColor: colorActivo,
      dividerColor: p.borde,
    );
  }

  static FloatingActionButtonThemeData _temaFab(_PaletaTema p) =>
      FloatingActionButtonThemeData(
        backgroundColor: p.primario,
        foregroundColor: p.onPrimary,
        elevation: 2,
        shape: const RoundedRectangleBorder(borderRadius: TokensRadio.lg),
      );
}

class _PaletaTema {
  final Brightness brightness;
  final Color fondo;
  final Color superficie;
  final Color superficieElevada;
  final Color primario;
  final Color onPrimary;
  final Color primarioContenedor;
  final Color onPrimaryContainer;
  final Color secundario;
  final Color onSecondary;
  final Color secundarioContenedor;
  final Color onSecondaryContainer;
  final Color borde;
  final Color bordeFoco;
  final Color textoPrimario;
  final Color textoSecundario;
  final Color textoMuted;
  final Color error;
  final Color onError;
  final Color errorContenedor;
  final Color onErrorContainer;

  const _PaletaTema({
    required this.brightness,
    required this.fondo,
    required this.superficie,
    required this.superficieElevada,
    required this.primario,
    required this.onPrimary,
    required this.primarioContenedor,
    required this.onPrimaryContainer,
    required this.secundario,
    required this.onSecondary,
    required this.secundarioContenedor,
    required this.onSecondaryContainer,
    required this.borde,
    required this.bordeFoco,
    required this.textoPrimario,
    required this.textoSecundario,
    required this.textoMuted,
    required this.error,
    required this.onError,
    required this.errorContenedor,
    required this.onErrorContainer,
  });
}
