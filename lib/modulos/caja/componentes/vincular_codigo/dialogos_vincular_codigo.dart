import 'package:bipenc/servicios/servicio_db_local.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';

/// Helpers de consulta y retroalimentación para la vinculación de códigos.
class DialogosVincularCodigo {
  const DialogosVincularCodigo._();

  /// Consulta los vínculos locales existentes asociados a [codigo].
  static Future<List<Map<String, dynamic>>> consultarVinculosExistentes(
    String codigo,
  ) async {
    try {
      return await ServicioDbLocal.getVinculosPorCodigo(codigo);
    } catch (e, st) {
      RegistroApp.warn(
        'Error consultando vínculos locales por código',
        tag: 'BARCODE',
        error: e,
        stackTrace: st,
      );
      return [];
    }
  }

  /// Muestra una alerta de confirmación cuando [existentes] no está vacío.
  static Future<bool?> mostrarAlertaDuplicado(
    BuildContext context,
    List<Map<String, dynamic>> existentes,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (dCtx) {
        final cs = Theme.of(dCtx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          title: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: TokensColor.advertencia,
              ),
              const SizedBox(width: 8),
              Text(
                'Código ya vinculado',
                style: TextStyle(color: cs.onSurface, fontSize: 16),
              ),
            ],
          ),
          content: Text(
            'Este código ya está vinculado a ${existentes.length} producto(s).\n\n'
            '¿Estás seguro de que también pertenece al producto seleccionado?',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(
                'Cancelar',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: TokensColor.advertencia,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
              ),
              onPressed: () => Navigator.pop(dCtx, true),
              child: const Text('Vincular igual'),
            ),
          ],
        );
      },
    );
  }

  /// Muestra un mensaje de confirmación tras vincular o corregir un código.
  static void mostrarExitoVinculo(
    BuildContext context, {
    required bool esModoCorreccion,
    required String codigoBarras,
    required String nombreProducto,
  }) {
    final mensaje = esModoCorreccion
        ? 'Vínculo corregido: "$nombreProducto"'
        : '"$codigoBarras" vinculado a "$nombreProducto"';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.link, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text(mensaje)),
          ],
        ),
        backgroundColor: TokensColor.exito,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  /// Muestra un mensaje de error cuando falla la vinculación.
  static void mostrarErrorVinculo(BuildContext context, Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error al vincular: $error'),
        backgroundColor: TokensColor.error,
      ),
    );
  }
}
