import 'package:bipenc/servicios/servicio_supabase.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'package:flutter/material.dart';

/// Muestra la confirmación y ejecuta la sincronización del catálogo local hacia Supabase.
Future<void> mostrarDialogoSincronizacionCatalogo(
  BuildContext context,
  ColorScheme cs,
) async {
  final confirm = await _confirmarSincronizacion(context);
  if (confirm != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(const SnackBar(content: Text('Sincronizando...')));
  try {
    final count = await ServicioSupabase.subirCatalogoLocal();
    if (!context.mounted) return;
    messenger.showSnackBar(SnackBar(content: Text('Sincronizados: $count')));
  } catch (e, st) {
    RegistroApp.error(
      'Error sincronizando catálogo local a la nube',
      tag: 'ADMIN',
      error: e,
      stackTrace: st,
    );
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('Error: $e'), backgroundColor: cs.error),
    );
  }
}

Future<bool?> _confirmarSincronizacion(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Confirmar Sincronización'),
      content: const Text(
        'Esto subirá todo tu catálogo local a la nube. ¿Continuar?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('CANCELAR'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('SUBIR'),
        ),
      ],
    ),
  );
}
