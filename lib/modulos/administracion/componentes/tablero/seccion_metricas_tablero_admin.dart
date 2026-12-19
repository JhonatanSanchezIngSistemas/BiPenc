import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'tarjetas_metricas_admin.dart';

/// Vista de la pestaña de métricas globales, mantenimiento y auditoría local.
class SeccionMetricasTableroAdmin extends StatelessWidget {
  /// Crea la sección principal de métricas del tablero de administración.
  const SeccionMetricasTableroAdmin({
    required this.isLoading,
    required this.totalHoy,
    required this.efectivo,
    required this.yape,
    required this.audits,
    required this.onRefresh,
    required this.onEditarPrecios,
    required this.onSincronizarCatalogo,
    super.key,
  });

  /// Indica si los datos iniciales siguen cargando.
  final bool isLoading;

  /// Total vendido en todas las cajas durante el día.
  final double totalHoy;

  /// Total cobrado en efectivo durante el día.
  final double efectivo;

  /// Total cobrado en Yape/Plin durante el día.
  final double yape;

  /// Registros recientes de auditoría local.
  final List<Map<String, dynamic>> audits;

  /// Recarga métricas, configuración y auditoría.
  final Future<void> Function() onRefresh;

  /// Navega a la edición de precios e inventario.
  final VoidCallback onEditarPrecios;

  /// Dispara el diálogo de sincronización de catálogo.
  final VoidCallback onSincronizarCatalogo;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (isLoading) {
      return Center(child: CircularProgressIndicator(color: cs.primary));
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _etiquetaSeccion('INGRESOS GLOBALES DE HOY (TODAS LAS CAJAS)', cs),
          const SizedBox(height: 12),
          _construirFilaPrincipalMetricas(cs),
          const SizedBox(height: 12),
          _construirFilaSecundariaMetricas(cs),
          const SizedBox(height: 24),
          _construirSeccionMantenimiento(cs),
          const SizedBox(height: 24),
          _etiquetaSeccion('AUDITORÍA Y SEGURIDAD (LOCAL)', cs),
          const SizedBox(height: 12),
          _ListaAuditoriaLocal(audits: audits, cs: cs),
        ],
      ),
    );
  }

  Widget _construirFilaPrincipalMetricas(ColorScheme cs) {
    return Row(
      children: [
        Expanded(
          child: TarjetaMetricaAdmin(
            titulo: 'TOTAL',
            valor: totalHoy,
            color: cs.tertiary,
            icono: Icons.attach_money,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TarjetaMetricaAdmin(
            titulo: 'EFECTIVO',
            valor: efectivo,
            color: cs.secondary,
            icono: Icons.money,
          ),
        ),
      ],
    );
  }

  Widget _construirFilaSecundariaMetricas(ColorScheme cs) {
    return Row(
      children: [
        Expanded(
          child: TarjetaMetricaAdmin(
            titulo: 'YAPE/PLIN',
            valor: yape,
            color: cs.primary,
            icono: Icons.phone_android,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _TarjetaEditarPrecios(cs: cs, onTap: onEditarPrecios),
        ),
      ],
    );
  }

  Widget _construirSeccionMantenimiento(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'MANTENIMIENTO DE DATOS',
          style: TextStyle(
            color: cs.error,
            fontWeight: FontWeight.bold,
            fontSize: 11,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        AccionCriticaAdmin(
          titulo: 'Sincronizar Catálogo con la Nube',
          subtitulo: 'Sube productos locales a Supabase.',
          icono: Icons.cloud_upload_outlined,
          color: cs.primary,
          onTap: onSincronizarCatalogo,
        ),
      ],
    );
  }

  Widget _etiquetaSeccion(String texto, ColorScheme cs) {
    return Text(
      texto,
      style: TextStyle(
        color: cs.onSurfaceVariant,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
    );
  }
}

class _TarjetaEditarPrecios extends StatelessWidget {
  const _TarjetaEditarPrecios({required this.cs, required this.onTap});

  final ColorScheme cs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cs.primaryContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Icon(Icons.inventory_2, color: cs.primary, size: 32),
            const SizedBox(height: 8),
            Text(
              'Editar Precios',
              style: TextStyle(
                color: cs.onPrimaryContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListaAuditoriaLocal extends StatelessWidget {
  const _ListaAuditoriaLocal({required this.audits, required this.cs});

  final List<Map<String, dynamic>> audits;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: audits.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No hay registros aún',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            )
          : Column(children: audits.map(_construirFilaAudit).toList()),
    );
  }

  Widget _construirFilaAudit(Map<String, dynamic> e) {
    final fecha = DateFormat('dd/MM HH:mm').format(
      DateTime.fromMillisecondsSinceEpoch(e['created_at'] as int),
    );
    return ListTile(
      dense: true,
      leading: Icon(Icons.security, color: cs.outline, size: 18),
      title: Text(e['accion'] ?? '', style: TextStyle(color: cs.onSurface)),
      subtitle: Text(
        '${e['usuario'] ?? '—'} • ${e['detalle'] ?? ''}',
        style: TextStyle(color: cs.onSurfaceVariant),
      ),
      trailing: Text(
        fecha,
        style: TextStyle(
          color: cs.outline,
          fontSize: 11,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
