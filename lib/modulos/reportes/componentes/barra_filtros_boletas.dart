import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

import '../logica/boletas_consulta_helper.dart';

/// Barra superior de búsqueda, métricas y filtros de la pantalla de boletas.
class BarraFiltrosBoletas extends StatelessWidget {
  /// Controlador de texto del buscador.
  final TextEditingController searchController;

  /// Filtro actualmente seleccionado.
  final FiltroBoleta filtro;

  /// Cantidad de elementos visibles en la vista activa.
  final int visiblesCount;

  /// Cantidad de comprobantes anulados en el historial cargado.
  final int anuladasCount;

  /// Cantidad de comprobantes pendientes de sincronización.
  final int pendientesSyncCount;

  /// Callback disparado al cambiar el texto de búsqueda.
  final ValueChanged<String> onSearchChanged;

  /// Callback disparado al limpiar la búsqueda.
  final VoidCallback onClearSearch;

  /// Callback disparado al seleccionar un filtro.
  final ValueChanged<FiltroBoleta> onFilterChanged;

  /// Crea la barra de búsqueda, KPIs y chips de filtro.
  const BarraFiltrosBoletas({
    super.key,
    required this.searchController,
    required this.filtro,
    required this.visiblesCount,
    required this.anuladasCount,
    required this.pendientesSyncCount,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final esVistaBajas = filtro == FiltroBoleta.bajasSunat;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              labelText: esVistaBajas
                  ? 'Buscar por RA, correlativo, ticket o motivo'
                  : 'Buscar por N° boleta/correlativo',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: onClearSearch,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricaBoleta(
                  label: 'Visibles',
                  value: '$visiblesCount',
                  color: cs.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricaBoleta(
                  label: 'Anuladas',
                  value: '$anuladasCount',
                  color: isDark ? const Color(0xFFF87171) : TokensColor.error,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricaBoleta(
                  label: 'Pend. Sync',
                  value: '$pendientesSyncCount',
                  color: isDark
                      ? const Color(0xFFFBBF24)
                      : TokensColor.advertencia,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _FilaFiltroBoletas(
            filter: filtro,
            onChanged: onFilterChanged,
          ),
        ],
      ),
    );
  }
}

class _MetricaBoleta extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricaBoleta({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: cs.surface,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaFiltroBoletas extends StatelessWidget {
  final FiltroBoleta filter;
  final ValueChanged<FiltroBoleta> onChanged;

  const _FilaFiltroBoletas({
    required this.filter,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip(context, FiltroBoleta.todas, 'Todas'),
          const SizedBox(width: 8),
          _chip(context, FiltroBoleta.vigentes, 'Vigentes'),
          const SizedBox(width: 8),
          _chip(context, FiltroBoleta.anuladas, 'Anuladas'),
          const SizedBox(width: 8),
          _chip(context, FiltroBoleta.pendientesSync, 'Pend. Sync'),
          const SizedBox(width: 8),
          _chip(context, FiltroBoleta.bajasSunat, 'Bajas SUNAT'),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, FiltroBoleta f, String label) {
    final cs = Theme.of(context).colorScheme;
    final active = filter == f;
    return InkWell(
      onTap: () => onChanged(f),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: active ? cs.primary : cs.surface,
          border: Border.all(
            color: active ? cs.primary : cs.outlineVariant,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: active ? cs.onPrimary : cs.onSurfaceVariant,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
