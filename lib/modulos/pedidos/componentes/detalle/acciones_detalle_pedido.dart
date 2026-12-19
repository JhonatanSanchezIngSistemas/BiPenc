import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';
import 'package:bipenc/servicios/servicio_pedidos.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Coordinador de acciones operativas del modal de detalle de pedido.
class AccionesDetallePedido {
  AccionesDetallePedido._();

  /// Abre el marcador telefónico del dispositivo si el pedido tiene teléfono.
  static Future<void> llamarCliente(Pedido orden) async {
    final tel = orden.telefonoContacto?.trim();
    if (tel == null || tel.isEmpty) return;
    final uri = Uri.parse('tel:$tel');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Abre WhatsApp con un mensaje prellenado de aviso de recojo.
  static Future<void> enviarWhatsApp(Pedido orden) async {
    final tel = orden.telefonoContacto?.trim();
    if (tel == null || tel.isEmpty) return;
    final msg = Uri.encodeComponent(
      'Buenas tardes ${orden.clienteNombre}, '
      'tu pedido está listo para recoger. Te esperamos hoy entre '
      '${DateFormat.Hm().format(orden.fechaRecojo)} '
      'en la tienda. Gracias por tu compra.',
    );
    final phone = tel.startsWith('+') ? tel : '+51$tel';
    final uri = Uri.parse('https://wa.me/$phone?text=$msg');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Comparte la primera URL de foto disponible del pedido.
  static Future<void> compartirPrimeraFoto(Pedido orden) async {
    if (orden.fotosUrls.isEmpty) return;
    await Share.shareUri(Uri.parse(orden.fotosUrls.first));
  }

  /// Solicita confirmación y marca el pedido como `CANCELADO` en el backend.
  static Future<bool> confirmarYEliminar({
    required BuildContext context,
    required Pedido orden,
    required ServicioPedidos service,
  }) async {
    final ok = await _mostrarDialogoEliminar(context);
    if (ok != true) return false;

    final deleted = await service.eliminarPedido(orden.id);
    if (!context.mounted) return deleted;
    _mostrarResultadoEliminacion(context, deleted);
    return deleted;
  }

  /// Marca el pedido como entregado y pagado en su totalidad.
  static Future<bool> marcarEntregado({
    required Pedido orden,
    required ServicioPedidos service,
  }) {
    return service.updatePedidoFinancial(
      order: orden,
      nuevoMontoPagado: orden.totalLista,
    );
  }

  /// Reinicia el monto adelantado a cero y cambia el estado a `PENDIENTE`.
  static Future<bool> marcarPorCobrar({
    required Pedido orden,
    required ServicioPedidos service,
  }) async {
    final okMonto = await service.updatePedidoFinancial(
      order: orden,
      nuevoMontoPagado: 0,
    );
    if (!okMonto) return false;
    return service.updatePedidoStatus(orden.id, 'PENDIENTE');
  }

  /// Envía la primera foto de lista del pedido a la impresora.
  static Future<void> imprimirLista({
    required BuildContext context,
    required Pedido orden,
  }) async {
    if (orden.fotosUrls.isEmpty) {
      if (!context.mounted) return;
      _mostrarSnack(
        context,
        'No hay foto de lista para imprimir',
        Theme.of(context).colorScheme.error,
      );
      return;
    }
    try {
      final ok =
          await ServicioImpresion().imprimirImagenLista(orden.fotosUrls.first);
      if (!context.mounted) return;
      _mostrarSnack(
        context,
        ok ? 'Lista enviada a la impresora' : 'No se pudo imprimir la lista',
        ok ? TokensColor.exito : TokensColor.advertencia,
      );
    } catch (e) {
      RegistroApp.error('Error imprimiendo lista: $e', tag: 'PRINT');
      if (!context.mounted) return;
      _mostrarSnack(
        context,
        'Error imprimiendo: $e',
        Theme.of(context).colorScheme.error,
      );
    }
  }

  /// Envía la comanda de alistamiento del pedido a la impresora.
  static Future<void> imprimirComandaAlistamiento({
    required BuildContext context,
    required Pedido orden,
  }) async {
    try {
      final ok = await ServicioImpresion().imprimirComandaAlistamiento(orden);
      if (!context.mounted) return;
      _mostrarSnack(
        context,
        ok
            ? 'Comanda de pedido impresa con éxito'
            : 'Impresora ocupada o comanda encolada',
        ok ? TokensColor.exito : TokensColor.advertencia,
      );
    } catch (e) {
      RegistroApp.error('Error imprimiendo comanda: $e', tag: 'PRINT');
    }
  }

  /// Carga el pedido en [ProveedorCaja], cierra el modal y navega a `/pos`.
  static void cargarEnCajaYCobrar(BuildContext context, Pedido orden) {
    final caja = context.read<ProveedorCaja>();
    caja.cargarDesdePedido(orden);
    Navigator.of(context).pop();
    context.go('/pos');
  }

  /// Carga el pedido en [ProveedorCaja] y abre `/pos` con metadatos extra.
  static Future<void> procesarEnPos(BuildContext context, Pedido orden) async {
    final caja = context.read<ProveedorCaja>();
    caja.cargarDesdePedido(orden);
    final router = GoRouter.of(context);
    await router.push('/pos', extra: {
      'orderId': orden.id,
      'fotoUrl': orden.fotosUrls.isNotEmpty ? orden.fotosUrls.first : null,
    });
  }

  static Future<bool?> _mostrarDialogoEliminar(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dialogScheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: dialogScheme.surface,
          title: Text(
            'Eliminar pedido',
            style: TextStyle(color: dialogScheme.onSurface),
          ),
          content: Text(
            'Esta acción marcará el pedido como CANCELADO. ¿Continuar?',
            style: TextStyle(color: dialogScheme.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );
  }

  static void _mostrarResultadoEliminacion(BuildContext context, bool deleted) {
    final scheme = Theme.of(context).colorScheme;
    if (deleted) {
      _mostrarSnack(context, 'Pedido eliminado (CANCELADO)', scheme.error);
      return;
    }
    _mostrarSnack(
      context,
      'No tienes permisos para eliminar',
      TokensColor.advertencia,
    );
  }

  static void _mostrarSnack(
    BuildContext context,
    String mensaje,
    Color backgroundColor,
  ) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: backgroundColor),
    );
  }
}
