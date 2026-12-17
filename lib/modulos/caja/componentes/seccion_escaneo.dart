import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/ui/comun/imagen_robusta.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

/// REFACTOR: Sección aislada de búsqueda/escaneo para el POS.
class SeccionEscaneo extends StatelessWidget {
  final TextEditingController searchCtrl;
  final bool buscando;
  final List<Producto> resultados;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClear;
  final void Function(Producto) onTapProducto;
  final void Function(Producto) onDetalleProducto;

  const SeccionEscaneo({
    super.key,
    required this.searchCtrl,
    required this.buscando,
    required this.resultados,
    required this.onQueryChanged,
    required this.onClear,
    required this.onTapProducto,
    required this.onDetalleProducto,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: TextField(
            controller: searchCtrl,
            style: const TextStyle(color: TokensColor.textoPrimario, fontSize: 13),
            onChanged: onQueryChanged,
            decoration: InputDecoration(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              hintText: 'Buscar por nombre, SKU o marca...',
              hintStyle: const TextStyle(color: TokensColor.textoMuted, fontSize: 12),
              prefixIcon:
                  const Icon(Icons.search, color: TokensColor.primario, size: 20),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (buscando)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: TokensColor.primario)),
                    ),
                  if (searchCtrl.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear,
                          color: TokensColor.textoMuted, size: 20),
                      onPressed: onClear,
                    ),
                ],
              ),
              filled: true,
              fillColor: TokensColor.superficie,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: TokensColor.borde)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: TokensColor.borde)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: TokensColor.bordeFoco)),
            ),
          ),
        ),
        if (resultados.isNotEmpty)
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            decoration: BoxDecoration(
              color: TokensColor.superficie,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: TokensColor.borde),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: resultados.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 1, color: TokensColor.borde),
              itemBuilder: (ctx, i) {
                final p = resultados[i];
                return ListTile(
                  dense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  leading: ImagenRobusta(
                    imagePath: p.imagenPath,
                    width: 44,
                    height: 44,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  title: Text(
                    p.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: TokensColor.textoPrimario,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${p.marca} • ${p.categoria}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: TokensColor.textoSecundario, fontSize: 11),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        p.precioBase <= 0
                            ? 'Sin precio'
                            : 'S/.${p.precioBase.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: p.precioBase <= 0
                              ? TokensColor.advertencia
                              : TokensColor.primario,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      if (p.precioMayorista < p.precioBase &&
                          p.precioMayorista > 0)
                        Text(
                          'May: S/.${p.precioMayorista.toStringAsFixed(2)}',
                          style: const TextStyle(
                              color: TokensColor.doradoTexto, fontSize: 10),
                        ),
                    ],
                  ),
                  onTap: () => onTapProducto(p),
                  onLongPress: () => onDetalleProducto(p),
                );
              },
            ),
          ),
      ],
    );
  }
}
