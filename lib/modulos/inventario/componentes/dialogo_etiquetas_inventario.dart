import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/producto.dart';
import 'package:bipenc/servicios/servicio_etiqueta_pdf.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Muestra el diálogo de confirmación para eliminar un producto.
Future<bool> confirmarEliminarProductoDialog(
  BuildContext context,
  Producto producto,
) async {
  final confirmado = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.grey.shade900,
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.red),
          SizedBox(width: 8),
          Text('Eliminar Producto', style: TextStyle(color: Colors.white)),
        ],
      ),
      content: Text(
        '¿Seguro que deseas borrar "${producto.nombre}"?\nID: ${producto.id}\n\nEsta acción es irreversible.',
        style: const TextStyle(color: Colors.white70),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  return confirmado == true;
}

/// Abre el selector de productos y cantidades para generar y compartir PDF de etiquetas.
Future<void> ejecutarImpresionEtiquetas(
  BuildContext context,
  List<Producto> productos,
) async {
  final messenger = ScaffoldMessenger.of(context);
  if (productos.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('No hay productos en la vista para etiquetar'),
        backgroundColor: Colors.orange,
      ),
    );
    return;
  }

  final selected = List<bool>.filled(productos.length, true);
  final cantidades = List<int>.filled(productos.length, 1);

  final confirmado = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setStateDialog) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Selecciona productos y cantidades',
            style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: 360,
          height: 420,
          child: ListView.builder(
            itemCount: productos.length,
            itemBuilder: (ctx, i) {
              final p = productos[i];
              return CheckboxListTile(
                value: selected[i],
                onChanged: (v) =>
                    setStateDialog(() => selected[i] = v ?? false),
                title: Text(p.nombre,
                    style: const TextStyle(color: Colors.white), maxLines: 2),
                subtitle: Row(
                  children: [
                    const Text('Copias:',
                        style: TextStyle(color: Colors.white54)),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 64,
                      child: TextFormField(
                        initialValue: cantidades[i].toString(),
                        keyboardType: const TextInputType.numberWithOptions(
                            signed: false),
                        style: const TextStyle(color: Colors.white),
                        onChanged: (v) {
                          final n = int.tryParse(v) ?? 1;
                          setStateDialog(
                              () => cantidades[i] = n.clamp(1, 30));
                        },
                      ),
                    ),
                  ],
                ),
                activeColor: Colors.teal,
                controlAffinity: ListTileControlAffinity.leading,
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Generar'),
          ),
        ],
      ),
    ),
  );

  if (!context.mounted || confirmado != true) return;

  final listaExpandida = <Producto>[];
  for (var i = 0; i < productos.length; i++) {
    if (!selected[i]) continue;
    for (var k = 0; k < cantidades[i]; k++) {
      listaExpandida.add(productos[i]);
    }
  }
  if (listaExpandida.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Debes seleccionar al menos un producto'),
        backgroundColor: Colors.orange,
      ),
    );
    return;
  }

  try {
    final pdf = await ServicioEtiquetaPdf.generateEtiquetasPdf(listaExpandida);
    await ServicioEtiquetaPdf.share(pdf);
    if (context.mounted) {
      messenger.showSnackBar(
        const SnackBar(
            content: Text('Etiquetas generadas con la selección elegida')),
      );
    }
  } catch (e) {
    RegistroApp.error('Error generando etiquetas', tag: 'ETIQUETAS', error: e);
    if (context.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text('Error generando etiquetas: $e')),
      );
    }
  }
}
