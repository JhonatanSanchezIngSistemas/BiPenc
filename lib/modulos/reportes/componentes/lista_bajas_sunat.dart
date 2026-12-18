import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

/// Listado modular de Comunicaciones de Baja (RA) registradas ante SUNAT.
class ListaBajasSunat extends StatelessWidget {
  final List<Map<String, dynamic>> bajas;
  final bool cargando;
  final Set<String> consultandoIds;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Map<String, dynamic> baja) onConsultarTicket;

  /// Crea la vista de historial de bajas SUNAT.
  const ListaBajasSunat({
    super.key,
    required this.bajas,
    required this.cargando,
    required this.consultandoIds,
    required this.onRefresh,
    required this.onConsultarTicket,
  });

  @override
  Widget build(BuildContext context) {
    if (cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    final cs = Theme.of(context).colorScheme;
    if (bajas.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Center(
              child: Text(
                'No hay comunicaciones de baja SUNAT registradas',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 12),
        itemCount: bajas.length,
        itemBuilder: (_, i) {
          final baja = bajas[i];
          final id = (baja['id'] ?? '').toString();
          return _TarjetaBajaSunat(
            baja: baja,
            consultando: consultandoIds.contains(id),
            onConsultarTicket: () => onConsultarTicket(baja),
          );
        },
      ),
    );
  }
}

class _TarjetaBajaSunat extends StatelessWidget {
  final Map<String, dynamic> baja;
  final bool consultando;
  final VoidCallback onConsultarTicket;

  const _TarjetaBajaSunat({
    required this.baja,
    required this.consultando,
    required this.onConsultarTicket,
  });

  @override
  Widget build(BuildContext context) {
    final ra = _texto(baja['identificador_ra'], fallback: 'RA-PENDIENTE');
    final corr = _texto(baja['correlativo'], fallback: '-');
    final ticket = _texto(baja['ticket_sunat'], fallback: 'Sin ticket');
    final motivo = _texto(baja['motivo'], fallback: 'Sin motivo');
    final solicitante = _texto(baja['solicitado_alias'], fallback: 'ADMIN');
    final fecha = _formatearFecha(
      baja['fecha_comunicacion'] ?? baja['fecha_generacion'] ?? baja['created_at'],
    );
    final estado = _texto(baja['estado_sunat'], fallback: 'pendiente').toLowerCase();
    final desc = (baja['sunat_description'] ?? '').toString().trim();
    final esPendiente = estado == 'pendiente';
    final tieneId = (baja['id'] ?? '').toString().trim().isNotEmpty;

    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final warningTextColor =
        isDark ? const Color(0xFFFDE68A) : TokensColor.advertenciaTexto;

    return Card(
      color: cs.surface,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    ra,
                    style: TextStyle(
                      color: cs.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
                _BadgeEstadoBaja(estado: estado),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Comprobante: $corr  •  Fecha: $fecha',
              style: TextStyle(
                color: cs.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Ticket SUNAT: $ticket',
              style: TextStyle(
                color: warningTextColor,
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Motivo: $motivo',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              'Solicitado por: $solicitante',
              style: TextStyle(
                color: cs.onSurfaceVariant.withValues(alpha: 0.78),
                fontSize: 11.5,
              ),
            ),
            if (desc.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'SUNAT: $desc',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5),
              ),
            ],
            if (esPendiente && tieneId) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: consultando ? null : onConsultarTicket,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  icon: consultando
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_outlined, size: 16),
                  label: Text(consultando ? 'Consultando...' : 'Consultar Ticket'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _texto(dynamic val, {required String fallback}) {
    final s = (val ?? '').toString().trim();
    return s.isEmpty ? fallback : s;
  }

  String _formatearFecha(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty) return '-';
    final dt = DateTime.tryParse(s);
    if (dt == null) return s;
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }
}

class _BadgeEstadoBaja extends StatelessWidget {
  final String estado;

  const _BadgeEstadoBaja({required this.estado});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final (label, bgColor, textColor, borderColor) = switch (estado) {
      'aceptado' => (
        'ACEPTADO',
        isDark ? const Color(0xFF14532D) : TokensColor.exitoContenedor,
        isDark ? const Color(0xFF86EFAC) : TokensColor.exitoTexto,
        isDark ? const Color(0xFF4ADE80) : TokensColor.exito,
      ),
      'rechazado' => (
        'RECHAZADO',
        isDark ? const Color(0xFF7F1D1D) : TokensColor.errorContenedor,
        isDark ? const Color(0xFFFCA5A5) : TokensColor.errorTexto,
        isDark ? const Color(0xFFF87171) : TokensColor.error,
      ),
      'pendiente' => (
        'PENDIENTE',
        isDark ? const Color(0xFF78350F) : TokensColor.advertenciaContenedor,
        isDark ? const Color(0xFFFDE68A) : TokensColor.advertenciaTexto,
        isDark ? const Color(0xFFFBBF24) : TokensColor.advertencia,
      ),
      _ => (
        estado.toUpperCase(),
        cs.surfaceContainerHighest,
        cs.onSurfaceVariant,
        cs.outlineVariant,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w800,
          fontSize: 10.5,
        ),
      ),
    );
  }
}
