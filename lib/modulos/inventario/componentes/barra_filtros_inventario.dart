import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/ui/indicador_conectividad.dart';
import 'package:bipenc/ui/modales/modal_escaner.dart';

/// AppBar con buscador, escáner QR/barras, acciones rápidas y barra de filtros.
class BarraFiltrosInventario extends StatelessWidget
    implements PreferredSizeWidget {
  final TextEditingController searchController;
  final List<String> filtrosDinamicos;
  final String filtroActivo;
  final int totalBorradoresConFoto;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSelectFiltro;
  final VoidCallback onAbrirProcesamientoIa;
  final VoidCallback onImprimirEtiquetas;

  const BarraFiltrosInventario({
    super.key,
    required this.searchController,
    required this.filtrosDinamicos,
    required this.filtroActivo,
    required this.totalBorradoresConFoto,
    required this.onSearchChanged,
    required this.onSelectFiltro,
    required this.onAbrirProcesamientoIa,
    required this.onImprimirEtiquetas,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 50);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: TokensColor.superficie,
      actions: [
        if (totalBorradoresConFoto > 0)
          IconButton(
            tooltip: 'Procesar $totalBorradoresConFoto fotos con IA',
            icon: const Icon(Icons.auto_awesome, color: Colors.amberAccent),
            onPressed: onAbrirProcesamientoIa,
          ),
        StreamBuilder<bool>(
          stream: ServicioImpresion().connectionStream,
          initialData: ServicioImpresion().estaConectado,
          builder: (context, snap) {
            final conectada = snap.data == true;
            return IconButton(
              tooltip: conectada
                  ? 'Impresora conectada — Imprimir etiquetas'
                  : 'Impresora desconectada — Configurar',
              icon: Icon(
                conectada ? Icons.print_rounded : Icons.print_disabled_rounded,
                color: conectada ? TokensColor.primario : Colors.white38,
              ),
              onPressed: conectada
                  ? onImprimirEtiquetas
                  : () => context.push('/settings/printer'),
            );
          },
        ),
        const ConectividadIndicador(),
      ],
      title: TextField(
        controller: searchController,
        onChanged: onSearchChanged,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: 'Buscar por nombre, SKU o marca...',
          hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
          border: InputBorder.none,
          icon: IconButton(
            icon: const Icon(Icons.qr_code_scanner, color: Colors.teal),
            onPressed: () async {
              final code =
                  await openScanner(context, title: 'Escanear para filtrar');
              if (code != null) {
                searchController.text = code;
                onSearchChanged(code);
              }
            },
          ),
          suffixIcon: IconButton(
            icon: const Icon(Icons.clear, color: Colors.white70),
            onPressed: () {
              searchController.clear();
              onSearchChanged('');
            },
          ),
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(50),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: filtrosDinamicos.map((cat) {
              final activo = filtroActivo == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  showCheckmark: false,
                  label: Text(
                    cat,
                    style: TextStyle(
                      color: activo
                          ? TokensColor.primario
                          : TokensColor.textoSecundario,
                      fontSize: 12,
                      fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  selected: activo,
                  selectedColor: TokensColor.primario.withValues(alpha: 0.18),
                  backgroundColor: Colors.white.withValues(alpha: 0.06),
                  side: BorderSide(
                    color: activo
                        ? TokensColor.primario
                        : Colors.white.withValues(alpha: 0.12),
                  ),
                  onSelected: (_) => onSelectFiltro(cat),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
