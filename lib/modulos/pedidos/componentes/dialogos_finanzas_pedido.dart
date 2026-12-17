import 'package:flutter/material.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import '../../../datos/modelos/pedido.dart';
import '../../../servicios/servicio_pedidos.dart';

/// Diálogos para registrar abonos y editar datos de contacto y finanzas de un pedido.
class DialogosFinanzasPedido {
  /// Muestra el diálogo para registrar un abono monetario a la lista escolar.
  static Future<double?> mostrarDialogoAbono({
    required BuildContext context,
    required Pedido orden,
    required ServicioPedidos service,
  }) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TokensColor.superficie,
        title: const Text('Registrar Abono',
            style: TextStyle(color: TokensColor.textoPrimario)),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(color: TokensColor.textoPrimario),
          decoration: const InputDecoration(
            labelText: 'Monto abonado (S/.)',
            labelStyle: TextStyle(color: TokensColor.textoSecundario),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (ok != true) return null;
    final monto = double.tryParse(ctrl.text.replaceAll(',', '.'));
    if (monto == null || monto <= 0) {
      if (!context.mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Monto inválido'),
            backgroundColor: TokensColor.error),
      );
      return null;
    }

    final nuevoPagado = orden.montoAdelantado + monto;
    final okUpdate = await service.updatePedidoFinancial(
      order: orden,
      nuevoMontoPagado: nuevoPagado,
    );

    if (!context.mounted) return null;
    if (!okUpdate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No se pudo guardar abono'),
            backgroundColor: TokensColor.error),
      );
      return null;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          (nuevoPagado >= orden.totalLista)
              ? 'Lista cancelada totalmente'
              : 'Abono registrado',
        ),
        backgroundColor: TokensColor.exito,
      ),
    );

    return nuevoPagado;
  }

  /// Muestra el diálogo para editar el total de la lista, teléfono y responsable.
  static Future<Pedido?> mostrarDialogoEditarFinanzas({
    required BuildContext context,
    required Pedido orden,
    required ServicioPedidos service,
  }) async {
    final totalCtrl =
        TextEditingController(text: orden.totalLista.toStringAsFixed(2));
    final telCtrl = TextEditingController(text: orden.telefonoContacto ?? '');
    final respCtrl = TextEditingController(text: orden.responsable ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: TokensColor.superficie,
        title: const Text('Editar Datos',
            style: TextStyle(color: TokensColor.textoPrimario)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: totalCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: TokensColor.textoPrimario),
              decoration: const InputDecoration(labelText: 'Total lista'),
            ),
            TextField(
              controller: telCtrl,
              keyboardType: TextInputType.phone,
              style: const TextStyle(color: TokensColor.textoPrimario),
              decoration: const InputDecoration(labelText: 'Teléfono'),
            ),
            TextField(
              controller: respCtrl,
              style: const TextStyle(color: TokensColor.textoPrimario),
              decoration: const InputDecoration(labelText: 'Responsable'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar')),
        ],
      ),
    );

    if (ok != true) return null;
    final total = double.tryParse(totalCtrl.text.replaceAll(',', '.'));
    if (total == null || total <= 0) {
      if (!context.mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Total inválido'),
            backgroundColor: TokensColor.error),
      );
      return null;
    }

    final nuevoTelefono = telCtrl.text.trim();
    final nuevoResponsable = respCtrl.text.trim();

    final updated = await service.updatePedidoFinancial(
      order: orden,
      nuevoTotalLista: total,
      nuevoTelefono: nuevoTelefono,
      nuevoResponsable: nuevoResponsable,
    );

    if (!context.mounted) return null;
    if (!updated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No se pudo actualizar'),
            backgroundColor: TokensColor.error),
      );
      return null;
    }

    return orden.copyWith(
      meta: orden.meta.copyWith(
        totalLista: total,
        telefono: nuevoTelefono,
        responsable: nuevoResponsable,
      ),
    );
  }
}
