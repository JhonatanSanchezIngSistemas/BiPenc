import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

import 'acciones_boleta.dart';

/// Tarjeta resumen de un comprobante en el listado de boletas y facturas.
class TarjetaBoleta extends StatelessWidget {
  /// Fila normalizada de la venta.
  final Map<String, dynamic> venta;

  /// Fila opcional de estado SUNAT asociada al correlativo.
  final Map<String, dynamic>? sunatRow;

  /// Acción para abrir la vista previa de ticket.
  final VoidCallback onPreview;

  /// Acción para reimprimir el comprobante.
  final VoidCallback onReimprimir;

  /// Acción para abrir las opciones de PDF.
  final VoidCallback onPdf;

  /// Acción para enviar o verificar el comprobante en SUNAT.
  final VoidCallback onSunat;

  /// Acción para anular o comunicar baja SUNAT (RA).
  final VoidCallback onAnular;

  /// Acción para reabrir una Nota de Venta en Caja.
  final VoidCallback onEditarEnCaja;

  /// Crea una tarjeta de comprobante con estilos adaptados a tema claro y oscuro.
  const TarjetaBoleta({
    super.key,
    required this.venta,
    required this.sunatRow,
    required this.onPreview,
    required this.onReimprimir,
    required this.onPdf,
    required this.onSunat,
    required this.onAnular,
    required this.onEditarEnCaja,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final total = ((venta['total'] ?? 0) as num).toDouble();
    final anulada = (venta['anulado'] ?? 0) == 1;
    final estadoSync = (venta['sincronizado'] ?? 0) == 1;
    final fecha = _formatearFecha((venta['creado_at'] ?? '').toString());
    final corrStr = (venta['correlativo'] ?? '').toString().trim();
    final corrUpper = corrStr.toUpperCase();
    final esComprobanteSunat =
        corrUpper.startsWith('F') || corrUpper.startsWith('B');
    final esNotaVenta = corrUpper.startsWith('NV');
    final estadoSunat =
        (sunatRow?['estado_sunat'] ?? venta['estado_sunat'] ?? '')
            .toString()
            .toLowerCase();
    final sunatAceptado = esComprobanteSunat && estadoSunat == 'aceptado';
    final pendienteAprobacion = estadoSunat == 'pendiente_aprobacion';
    final estilo = _resolverEstiloEstado(
      cs: cs,
      isDark: isDark,
      anulada: anulada,
      esComprobanteSunat: esComprobanteSunat,
      sunatAceptado: sunatAceptado,
      pendienteAprobacion: pendienteAprobacion,
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: estilo.borderCol, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    corrStr.isNotEmpty ? corrStr : 'Ticket #${venta['id']}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                _InsigniaEstado(estilo: estilo),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Total: S/. ${total.toStringAsFixed(2)} • $fecha\n'
              'Estado: ${anulada ? 'ANULADO' : 'VIGENTE'} • Sync: ${estadoSync ? 'OK' : 'PENDIENTE'}',
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 13,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 10),
            AccionesBoleta(
              anulada: anulada,
              esComprobanteSunat: esComprobanteSunat,
              esNotaVenta: esNotaVenta,
              sunatAceptado: sunatAceptado,
              pendienteAprobacion: pendienteAprobacion,
              onPreview: onPreview,
              onReimprimir: onReimprimir,
              onPdf: onPdf,
              onSunat: onSunat,
              onAnular: onAnular,
              onEditarEnCaja: onEditarEnCaja,
            ),
          ],
        ),
      ),
    );
  }

  String _formatearFecha(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '-';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  _EstiloEstadoBoleta _resolverEstiloEstado({
    required ColorScheme cs,
    required bool isDark,
    required bool anulada,
    required bool esComprobanteSunat,
    required bool sunatAceptado,
    required bool pendienteAprobacion,
  }) {
    if (anulada) {
      return _EstiloEstadoBoleta(
        borderCol: (isDark ? const Color(0xFFF87171) : TokensColor.error)
            .withValues(alpha: 0.45),
        badgeText: 'ANULADO',
        badgeBg:
            isDark ? const Color(0xFF7F1D1D) : TokensColor.errorContenedor,
        badgeColor:
            isDark ? const Color(0xFFFCA5A5) : TokensColor.errorTexto,
      );
    }
    if (!esComprobanteSunat) {
      return _EstiloEstadoBoleta(
        borderCol: cs.outlineVariant,
        badgeText: 'NOTA INTERNA',
        badgeBg: cs.surfaceContainerHighest,
        badgeColor: cs.onSurfaceVariant,
      );
    }
    if (sunatAceptado) {
      return _EstiloEstadoBoleta(
        borderCol: (isDark ? const Color(0xFF4ADE80) : TokensColor.exito)
            .withValues(alpha: 0.45),
        badgeText: 'SUNAT ACEPTADO',
        badgeBg:
            isDark ? const Color(0xFF14532D) : TokensColor.exitoContenedor,
        badgeColor:
            isDark ? const Color(0xFF86EFAC) : TokensColor.exitoTexto,
      );
    }
    if (pendienteAprobacion) {
      return _EstiloEstadoBoleta(
        borderCol: cs.outlineVariant,
        badgeText: 'PEND. APROBACIÓN',
        badgeBg: cs.surfaceContainerHighest,
        badgeColor: cs.onSurfaceVariant,
      );
    }
    return _EstiloEstadoBoleta(
      borderCol: (isDark ? const Color(0xFFFBBF24) : TokensColor.advertencia)
          .withValues(alpha: 0.5),
      badgeText: 'PENDIENTE SUNAT',
      badgeBg: isDark
          ? const Color(0xFF78350F)
          : TokensColor.advertenciaContenedor,
      badgeColor:
          isDark ? const Color(0xFFFDE68A) : TokensColor.advertenciaTexto,
    );
  }
}

class _EstiloEstadoBoleta {
  final Color borderCol;
  final String badgeText;
  final Color badgeBg;
  final Color badgeColor;

  const _EstiloEstadoBoleta({
    required this.borderCol,
    required this.badgeText,
    required this.badgeBg,
    required this.badgeColor,
  });
}

class _InsigniaEstado extends StatelessWidget {
  final _EstiloEstadoBoleta estilo;

  const _InsigniaEstado({required this.estilo});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: estilo.badgeBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: estilo.borderCol),
      ),
      child: Text(
        estilo.badgeText,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: estilo.badgeColor,
        ),
      ),
    );
  }
}
