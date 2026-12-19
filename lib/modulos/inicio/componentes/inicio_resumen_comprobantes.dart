import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

/// Encabezado con saludo personalizado y badge del rol activo en inicio.
class EncabezadoSaludoInicio extends StatelessWidget {
  /// Alias visible del usuario autenticado.
  final String alias;

  /// Nombre del rol activo mostrado en la insignia.
  final String rol;

  /// Indica si el usuario posee permisos de administración.
  final bool esAdmin;
  /// Versión completa visible de la aplicación.
  final String? version;

  /// Crea el encabezado de saludo para la pantalla de inicio.
  const EncabezadoSaludoInicio({
    super.key,
    required this.alias,
    required this.rol,
    required this.esAdmin,
    this.version,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Row(
      children: [
        Expanded(
          child: Text(
            'Hola, $alias',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            _InsigniaRol(rol: rol, esAdmin: esAdmin, isDark: isDark),
            if (version != null) ...[
              const SizedBox(height: 4),
              Text(
                version!,
                style: TextStyle(
                  fontSize: 10,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _InsigniaRol extends StatelessWidget {
  final String rol;
  final bool esAdmin;
  final bool isDark;

  const _InsigniaRol({
    required this.rol,
    required this.esAdmin,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: esAdmin
            ? scheme.primaryContainer
            : (isDark
                ? scheme.surfaceContainerHighest
                : TokensColor.doradoContenedor),
        borderRadius: TokensRadio.pildora,
      ),
      child: Text(
        rol,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: esAdmin
              ? scheme.primary
              : (isDark ? TokensColor.dorado : TokensColor.doradoTexto),
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

/// Tarjeta que resume la cantidad de facturas, boletas y notas de venta del día.
class TarjetaComprobantesDia extends StatelessWidget {
  /// Total de facturas emitidas en la fecha seleccionada.
  final int facturas;

  /// Total de boletas emitidas en la fecha seleccionada.
  final int boletas;

  /// Total de notas de venta emitidas en la fecha seleccionada.
  final int notasVenta;

  /// Crea la tarjeta horizontal de desglose de comprobantes diarios.
  const TarjetaComprobantesDia({
    super.key,
    required this.facturas,
    required this.boletas,
    required this.notasVenta,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dividerColor = scheme.outline.withValues(alpha: 0.3);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: TokensRadio.lg,
        border: Border.all(color: dividerColor),
      ),
      child: Row(
        children: [
          _ColumnaComprobante(etiqueta: 'Facturas', cantidad: facturas),
          Container(width: 1, height: 30, color: dividerColor),
          _ColumnaComprobante(etiqueta: 'Boletas', cantidad: boletas),
          Container(width: 1, height: 30, color: dividerColor),
          _ColumnaComprobante(etiqueta: 'Notas de venta', cantidad: notasVenta),
        ],
      ),
    );
  }
}

class _ColumnaComprobante extends StatelessWidget {
  final String etiqueta;
  final int cantidad;

  const _ColumnaComprobante({
    required this.etiqueta,
    required this.cantidad,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$cantidad',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etiqueta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner interactivo que alerta al administrador sobre comprobantes SUNAT pendientes.
class FilaPendientesSunat extends StatelessWidget {
  /// Número de comprobantes pendientes de aprobación SUNAT.
  final int cantidad;

  /// Acción ejecutada al tocar la fila.
  final VoidCallback onTap;

  /// Crea la fila de alerta para comprobantes pendientes de aprobación SUNAT.
  const FilaPendientesSunat({
    super.key,
    required this.cantidad,
    required this.onTap,
  });

  String get _textoCantidad {
    final numLabel = cantidad >= 50 ? '50+' : '$cantidad';
    final sufijo = cantidad == 1
        ? 'pendiente de aprobación SUNAT'
        : 'pendientes de aprobación SUNAT';
    return '$numLabel $sufijo';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? TokensColor.advertencia.withValues(alpha: 0.14)
        : TokensColor.advertenciaContenedor;
    final fgColor = TokensColor.advertenciaAcentoPara(isDark);

    return Material(
      color: bgColor,
      borderRadius: TokensRadio.md,
      child: InkWell(
        onTap: onTap,
        borderRadius: TokensRadio.md,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: TokensRadio.md,
            border: Border.all(
              color: TokensColor.advertencia.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.pending_actions_rounded,
                size: 18,
                color: TokensColor.advertencia,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _textoCantidad,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fgColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: fgColor),
            ],
          ),
        ),
      ),
    );
  }
}
