import 'package:flutter/material.dart';

/// Tarjeta KPI monetaria con alineación tabular para el tablero admin.
class TarjetaMetricaAdmin extends StatelessWidget {
  /// Crea una tarjeta de métrica monetaria.
  const TarjetaMetricaAdmin({
    required this.titulo,
    required this.valor,
    required this.color,
    required this.icono,
    super.key,
  });

  /// Etiqueta corta de la métrica.
  final String titulo;

  /// Monto en soles a mostrar.
  final double valor;

  /// Color semántico de énfasis.
  final Color color;

  /// Icono representativo de la métrica.
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, color: color, size: 16),
              const SizedBox(width: 6),
              Text(
                titulo,
                style: TextStyle(
                  color: color.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'S/. ${valor.toStringAsFixed(2)}',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 22,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Elemento de acción administrativa destacada en mantenimiento de datos.
class AccionCriticaAdmin extends StatelessWidget {
  /// Crea un mosaico de acción de mantenimiento.
  const AccionCriticaAdmin({
    required this.titulo,
    required this.subtitulo,
    required this.icono,
    required this.color,
    required this.onTap,
    super.key,
  });

  /// Título de la acción.
  final String titulo;

  /// Descripción breve de la acción.
  final String subtitulo;

  /// Icono principal de la acción.
  final IconData icono;

  /// Color del icono principal.
  final Color color;

  /// Callback al pulsar la acción.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      tileColor: cs.surfaceContainerLow,
      leading: Icon(icono, color: color),
      title: Text(
        titulo,
        style: TextStyle(
          color: cs.onSurface,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitulo,
        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
      ),
      trailing: Icon(Icons.chevron_right, color: cs.outline),
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outlineVariant),
      ),
    );
  }
}
