import 'package:flutter/material.dart';
import '../diseno/componentes_figma.dart';
import '../diseno/tokens.dart';

/// Utilidades centralizadas para notificaciones breves (`SnackBar`) en BiPenc.
abstract final class AvisosUi {
  /// Muestra un aviso de éxito adaptado a Light y Dark Mode.
  static void exito(
    BuildContext context,
    String mensaje, {
    Duration duracion = const Duration(seconds: 3),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _mostrar(
      context,
      mensaje: mensaje,
      fondo: TokensColor.exitoSolidoPara(isDark),
      frente: Colors.white,
      icono: Icons.check_circle_outline,
      duracion: duracion,
    );
  }

  /// Muestra un aviso de error adaptado a Light y Dark Mode.
  static void error(
    BuildContext context,
    String mensaje, {
    Duration duracion = const Duration(seconds: 4),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _mostrar(
      context,
      mensaje: mensaje,
      fondo: TokensColor.errorSolidoPara(isDark),
      frente: Colors.white,
      icono: Icons.error_outline,
      duracion: duracion,
    );
  }

  /// Muestra un aviso de advertencia adaptado a Light y Dark Mode.
  static void advertencia(
    BuildContext context,
    String mensaje, {
    Duration duracion = const Duration(seconds: 4),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _mostrar(
      context,
      mensaje: mensaje,
      fondo: TokensColor.advertenciaSolidoPara(isDark),
      frente: Colors.white,
      icono: Icons.warning_amber_rounded,
      duracion: duracion,
    );
  }

  /// Muestra un aviso informativo adaptado a Light y Dark Mode.
  static void info(
    BuildContext context,
    String mensaje, {
    Duration duracion = const Duration(seconds: 3),
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _mostrar(
      context,
      mensaje: mensaje,
      fondo: TokensColor.infoPara(isDark),
      frente: isDark ? TokensColor.fondoOscuro : Colors.white,
      icono: Icons.info_outline,
      duracion: duracion,
    );
  }

  static void _mostrar(
    BuildContext context, {
    required String mensaje,
    required Color fondo,
    required Color frente,
    required IconData icono,
    required Duration duracion,
  }) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duracion,
          behavior: SnackBarBehavior.floating,
          backgroundColor: fondo,
          shape: const RoundedRectangleBorder(borderRadius: TokensRadio.sm),
          margin: const EdgeInsets.all(TokensEspacio.md),
          content: _contenido(mensaje, frente, icono),
        ),
      );
  }

  static Widget _contenido(String mensaje, Color frente, IconData icono) {
    return Row(
      children: [
        Icon(icono, color: frente, size: TokensIcono.md),
        const SizedBox(width: TokensEspacio.xs),
        Expanded(
          child: Text(
            mensaje,
            style: TokensTipografia.cuerpo.copyWith(color: frente),
          ),
        ),
      ],
    );
  }
}

/// Utilidades centralizadas para diálogos de confirmación en BiPenc.
abstract final class DialogosUi {
  /// Muestra un diálogo modal de confirmación y retorna `true` si se acepta.
  ///
  /// Si el usuario cancela o cierra el diálogo, retorna `false`.
  static Future<bool> confirmar(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    String textoConfirmar = 'Confirmar',
    String textoCancelar = 'Cancelar',
    bool esDestructivo = false,
    IconData? icono,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => _DialogoConfirmacion(
        titulo: titulo,
        mensaje: mensaje,
        textoConfirmar: textoConfirmar,
        textoCancelar: textoCancelar,
        esDestructivo: esDestructivo,
        isDark: isDark,
        icono: icono,
      ),
    );
    return confirmado ?? false;
  }
}

class _DialogoConfirmacion extends StatelessWidget {
  final String titulo;
  final String mensaje;
  final String textoConfirmar;
  final String textoCancelar;
  final bool esDestructivo;
  final bool isDark;
  final IconData? icono;

  const _DialogoConfirmacion({
    required this.titulo,
    required this.mensaje,
    required this.textoConfirmar,
    required this.textoCancelar,
    required this.esDestructivo,
    required this.isDark,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    final acento = esDestructivo
        ? TokensColor.errorPara(isDark)
        : TokensColor.infoPara(isDark);
    return AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: TokensRadio.lg),
      icon: icono != null ? Icon(icono, color: acento, size: TokensIcono.lg) : null,
      title: Text(titulo),
      content: Text(mensaje),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(textoCancelar),
        ),
        FilledButton(
          style: esDestructivo ? _estiloDestructivo() : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(textoConfirmar),
        ),
      ],
    );
  }

  ButtonStyle _estiloDestructivo() => FilledButton.styleFrom(
        backgroundColor: TokensColor.errorSolidoPara(isDark),
        foregroundColor: Colors.white,
      );
}

/// Utilidad centralizada para mostrar hojas inferiores modales adaptables.
abstract final class HojaInferiorUi {
  /// Abre una hoja inferior modal con `SafeArea`, radio superior y manejo de teclado.
  ///
  /// Cuando se provee [titulo], incluye automáticamente [EncabezadoHojaInferior].
  static Future<T?> mostrar<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    String? titulo,
    bool esDeslizable = true,
    bool mostrarTirador = true,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: esDeslizable,
      enableDrag: esDeslizable,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.0)),
      ),
      builder: (ctx) => _envolverContenido(
        ctx,
        builder(ctx),
        titulo: titulo,
        mostrarTirador: mostrarTirador,
        isDark: isDark,
      ),
    );
  }

  static Widget _envolverContenido(
    BuildContext context,
    Widget child, {
    required String? titulo,
    required bool mostrarTirador,
    required bool isDark,
  }) {
    final insetInferior = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: insetInferior),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (titulo != null)
            EncabezadoHojaInferior(titulo: titulo)
          else if (mostrarTirador)
            _tirador(isDark),
          Flexible(child: child),
        ],
      ),
    );
  }

  static Widget _tirador(bool isDark) => Padding(
        padding: const EdgeInsets.symmetric(vertical: TokensEspacio.xs),
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: isDark ? TokensColor.bordeOscuro : TokensColor.borde,
            borderRadius: TokensRadio.pildora,
          ),
        ),
      );
}
