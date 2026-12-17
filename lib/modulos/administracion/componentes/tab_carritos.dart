import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:bipenc/ui/diseno/tokens.dart';

class TabCarritos extends StatelessWidget {
  final List<Map<String, dynamic>> carritos;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  const TabCarritos({
    super.key,
    required this.carritos,
    required this.enabled,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: SwitchListTile(
            value: enabled,
            onChanged: onToggle,
            title: const Text('Monitoreo de carritos en vivo',
                style: TextStyle(color: TokensColor.textoPrimario, fontWeight: FontWeight.bold)),
            subtitle: const Text(
              'Envia snapshots cada 5s solo si hay cambios. Solo Admin.',
              style: TextStyle(color: TokensColor.textoSecundario, fontSize: 12),
            ),
            activeThumbColor: TokensColor.primario,
          ),
        ),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
    if (!enabled) {
      return const Center(
        child: Text('Monitoreo desactivado',
            style: TextStyle(color: TokensColor.textoSecundario)),
      );
    }
    if (carritos.isEmpty) {
      return const Center(
        child: Text('Sin carritos en vivo (nadie está vendiendo ahora)',
            style: TextStyle(color: TokensColor.textoSecundario)),
      );
    }

    final now = DateTime.now();
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: carritos.length,
      itemBuilder: (context, i) {
        final c = carritos[i];
        final alias = (c['alias'] ?? 'Vendedor').toString();
        final rol = (c['rol'] ?? 'VENTAS').toString().toUpperCase();
        final activeIndex = (c['active_cart_index'] as num?)?.toInt() ?? 0;
        final activeTotal = (c['active_cart_total'] as num?)?.toDouble() ?? 0;
        final activeCount = (c['active_cart_items_count'] as num?)?.toInt() ?? 0;
        final updatedStr = (c['updated_at'] ?? '').toString();
        final updated = DateTime.tryParse(updatedStr)?.toLocal();
        
        // Un carrito se considera "stale" (estancado) si no se actualiza en 3 minutos
        final stale = updated != null && 
            now.difference(updated) > const Duration(minutes: 3);

        final itemsPreview = (c['items_preview'] is List)
            ? (c['items_preview'] as List)
            : const [];

        return Card(
          color: TokensColor.superficie,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: stale 
                ? TokensColor.error.withValues(alpha: 0.4) 
                : TokensColor.borde
            ),
          ),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            title: Text('$alias • $rol',
                style: const TextStyle(
                    color: TokensColor.textoPrimario, fontWeight: FontWeight.bold)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text('Carrito activo: C${activeIndex + 1} • $activeCount ítems',
                    style: const TextStyle(color: TokensColor.textoSecundario, fontSize: 12)),
                Text('Total: S/. ${activeTotal.toStringAsFixed(2)}',
                    style: const TextStyle(
                        color: TokensColor.primario, fontWeight: FontWeight.bold)),
              ],
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (updated != null)
                  Text(DateFormat('HH:mm:ss').format(updated),
                      style: TextStyle(
                          color: stale ? TokensColor.error : TokensColor.textoMuted,
                          fontSize: 11)),
                const Icon(Icons.expand_more, color: TokensColor.textoMuted, size: 20),
              ],
            ),
            children: [
              if (itemsPreview.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text('El carrito no tiene productos',
                      style: TextStyle(color: TokensColor.textoMuted, fontSize: 12)),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(color: TokensColor.borde),
                      const Text('VISTRA PREVIA DE PRODUCTOS:',
                          style: TextStyle(
                              color: TokensColor.textoMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...itemsPreview.take(8).map((it) {
                        final nombre = (it['nombre'] ?? 'Producto').toString();
                        final cantidad = (it['cantidad'] as num?)?.toDouble() ?? 0;
                        final precio = (it['precio'] as num?)?.toDouble() ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Text('•', style: TextStyle(color: TokensColor.primario.withValues(alpha: 0.6))),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(nombre,
                                    style: const TextStyle(
                                        color: TokensColor.textoPrimario, fontSize: 11)),
                              ),
                              Text(
                                '${cantidad.toStringAsFixed(1)} x S/. ${precio.toStringAsFixed(2)}',
                                style: const TextStyle(
                                    color: TokensColor.textoSecundario, fontSize: 11),
                              ),
                            ],
                          ),
                        );
                      }),
                      if (itemsPreview.length > 8)
                        Text('... y ${itemsPreview.length - 8} más',
                            style: const TextStyle(
                                color: TokensColor.textoMuted, fontSize: 10)),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
