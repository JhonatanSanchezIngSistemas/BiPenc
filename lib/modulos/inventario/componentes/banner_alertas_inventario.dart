import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// Banner de alerta cuando existen borradores con foto listos para limpiar con IA.
class BannerBorradoresIa extends StatelessWidget {
  final int totalBorradores;
  final VoidCallback onProcesar;

  const BannerBorradoresIa({
    super.key,
    required this.totalBorradores,
    required this.onProcesar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: TokensColor.doradoContenedor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: TokensColor.dorado, width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, color: TokensColor.dorado, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$totalBorradores fotos en crudo listas para IA',
              style: const TextStyle(
                color: TokensColor.doradoTexto,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: TokensColor.dorado,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            icon: const Icon(Icons.auto_fix_high, size: 16),
            label: const Text('Limpiar Fondos',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
            onPressed: onProcesar,
          ),
        ],
      ),
    );
  }
}

/// Banner compacto que indica que el inventario se está mostrando desde SQLite local.
class BannerModoOfflineInventario extends StatelessWidget {
  const BannerModoOfflineInventario({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: TokensColor.advertenciaContenedor,
      child: const Row(
        children: [
          Icon(Icons.wifi_off, size: 14, color: TokensColor.advertenciaTexto),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Modo offline: usando inventario local',
              style:
                  TextStyle(color: TokensColor.advertenciaTexto, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vista vacía para cuando no existen productos registrados aún.
class EstadoVacioInventario extends StatelessWidget {
  const EstadoVacioInventario({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined,
                size: 80, color: TokensColor.borde),
            SizedBox(height: 24),
            Text('Sin productos registrados',
                style: TextStyle(
                    fontSize: 18, color: TokensColor.textoSecundario)),
            SizedBox(height: 12),
            Text(
              'Usa "Completo" para registrar el primer producto.',
              textAlign: TextAlign.center,
              style: TextStyle(color: TokensColor.textoMuted, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
