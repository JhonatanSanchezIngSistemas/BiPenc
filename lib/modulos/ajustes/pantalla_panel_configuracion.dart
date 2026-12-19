import 'package:flutter/material.dart';
import 'pantalla_ajustes.dart';
import 'pantalla_config_empresa.dart';
import 'pantalla_config_impresora.dart';
import 'pantalla_correlativos.dart';

/// Panel unificado de configuración con 4 pestañas:
/// Empresa, Impresora 80mm, Correlativos y Sistema.
class PantallaPanelConfiguracion extends StatelessWidget {
  const PantallaPanelConfiguracion({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        appBar: AppBar(
          backgroundColor: colorScheme.surface,
          foregroundColor: colorScheme.onSurface,
          elevation: 0,
          title: const Text('Configuración'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: colorScheme.primary,
            unselectedLabelColor: colorScheme.onSurfaceVariant,
            indicatorColor: colorScheme.primary,
            tabs: const [
              Tab(text: 'Empresa'),
              Tab(text: 'Impresora 80mm'),
              Tab(text: 'Correlativos'),
              Tab(text: 'Sistema'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            PantallaConfigEmpresa(embebida: true),
            PantallaConfigImpresora(embebida: true),
            PantallaCorrelativos(embebida: true),
            PantallaAjustes(embebida: true),
          ],
        ),
      ),
    );
  }
}
