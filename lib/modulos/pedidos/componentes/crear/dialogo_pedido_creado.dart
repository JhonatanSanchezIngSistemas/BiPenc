import 'package:bipenc/datos/modelos/pedido.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Mensajes y diálogo posterior a la creación de un pedido.
class DialogoPedidoCreado {
  const DialogoPedidoCreado._();

  /// Muestra un snackbar de error usando el color semántico del tema activo.
  static void mostrarError(BuildContext context, String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  /// Muestra el snackbar de confirmación al crear un pedido.
  static void mostrarExito(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pedido creado'),
        backgroundColor: TokensColor.exito,
      ),
    );
  }

  /// Pregunta al usuario si desea abrir el POS con la referencia de [pedido].
  static Future<void> mostrarIrAPos(BuildContext context, Pedido pedido) {
    final router = GoRouter.of(context);
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Registrar productos ahora?'),
        content: const Text(
          'Puedes abrir el POS con la foto de la lista como referencia y escanear directamente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Después'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              router.go(
                '/pos',
                extra: {
                  'orderId': pedido.id,
                  'fotoUrl': pedido.fotosUrls.isNotEmpty
                      ? pedido.fotosUrls.first
                      : null,
                },
              );
            },
            child: const Text('Ir al POS'),
          ),
        ],
      ),
    );
  }
}
