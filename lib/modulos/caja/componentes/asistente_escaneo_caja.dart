import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/ui/modales/modal_escaner.dart';
import 'package:bipenc/utilidades/registro_app.dart';
import 'hoja_vincular_codigo.dart';
import 'resolvedor_conflicto_producto.dart';

/// Ejecuta un escaneo simple y resuelve coincidencias, conflictos o código nuevo.
Future<void> iniciarEscaneoSimpleCaja(
  BuildContext context,
  ProveedorCaja pos,
) async {
  RegistroApp.info('Botón Escanear código', tag: 'UX_ACCION');
  final code = await openScanner(context, title: 'Escanear Producto');
  if (code == null || !context.mounted) return;

  final productos = await pos.buscarPorCodigoAmbiguo(code);
  if (!context.mounted) return;

  if (productos.length == 1) {
    pos.agregarProducto(productos.first);
    return;
  }
  if (productos.length > 1) {
    final seleccionado = await showResolvedorConflictoProducto(
      context,
      codigo: code,
      productos: productos,
    );
    if (context.mounted && seleccionado != null) {
      pos.agregarProducto(seleccionado);
    }
    return;
  }

  await _manejarCodigoDesconocido(context, pos, code);
}

/// Resuelve un código detectado durante el modo ráfaga sin duplicar la lógica de UI.
Future<void> procesarCodigoRafagaCaja(
  BuildContext context, {
  required String code,
  required ProveedorCaja pos,
  required MobileScannerController controller,
  required bool Function() isRafagaActiva,
}) async {
  final productos = await pos.buscarPorCodigoAmbiguo(code);
  if (!context.mounted) return;

  if (productos.length == 1) {
    pos.agregarProducto(productos.first);
    HapticFeedback.lightImpact();
    SystemSound.play(SystemSoundType.click);
    return;
  }
  if (productos.length > 1) {
    await _resolverConflictoRafaga(
      context,
      code: code,
      productos: productos,
      pos: pos,
      controller: controller,
      isRafagaActiva: isRafagaActiva,
    );
    return;
  }

  _notificarNoEncontradoRafaga(
    context,
    code: code,
    pos: pos,
    controller: controller,
    isRafagaActiva: isRafagaActiva,
  );
}

Future<void> _resolverConflictoRafaga(
  BuildContext context, {
  required String code,
  required List<Producto> productos,
  required ProveedorCaja pos,
  required MobileScannerController controller,
  required bool Function() isRafagaActiva,
}) async {
  controller.stop();
  final seleccionado = await showResolvedorConflictoProducto(
    context,
    codigo: code,
    productos: productos,
  );
  if (!context.mounted) return;
  if (seleccionado != null) {
    pos.agregarProducto(seleccionado);
    HapticFeedback.lightImpact();
  }
  if (isRafagaActiva()) controller.start();
}

void _notificarNoEncontradoRafaga(
  BuildContext context, {
  required String code,
  required ProveedorCaja pos,
  required MobileScannerController controller,
  required bool Function() isRafagaActiva,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('No encontrado: $code'),
      backgroundColor: TokensColor.advertencia,
      duration: const Duration(seconds: 3),
      action: SnackBarAction(
        label: 'Vincular',
        textColor: Colors.white,
        onPressed: () async {
          controller.stop();
          if (!context.mounted) return;
          await showHojaVincularCodigo(context, pos: pos, codigoBarras: code);
          if (isRafagaActiva() && context.mounted) controller.start();
        },
      ),
    ),
  );
}

Future<void> _manejarCodigoDesconocido(
  BuildContext context,
  ProveedorCaja pos,
  String code,
) async {
  final accion = await _mostrarDialogoCodigoDesconocido(context, code);
  if (!context.mounted) return;
  if (accion == 'vincular') {
    await showHojaVincularCodigo(context, pos: pos, codigoBarras: code);
  } else if (accion == 'crear') {
    final agregado = await context.push<bool>(
      '/inventario/nuevo',
      extra: {'initialSku': code},
    );
    if (!context.mounted || agregado != true) return;
    final nuevo = await pos.buscarProducto(code);
    if (nuevo != null) pos.agregarProducto(nuevo);
  }
}

Future<String?> _mostrarDialogoCodigoDesconocido(
  BuildContext context,
  String code,
) {
  final cs = Theme.of(context).colorScheme;
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: cs.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.search_off, color: TokensColor.advertencia),
          const SizedBox(width: 8),
          Text(
            'Producto no encontrado',
            style: TextStyle(color: cs.onSurface, fontSize: 16),
          ),
        ],
      ),
      content: Text(
        'No se encontró ningún producto con el código:\n\n"$code"',
        style: TextStyle(color: cs.onSurfaceVariant),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'cancel'),
          child: Text('Cancelar', style: TextStyle(color: cs.onSurfaceVariant)),
        ),
        TextButton.icon(
          onPressed: () => Navigator.pop(ctx, 'vincular'),
          icon: Icon(Icons.link, size: 16, color: cs.primary),
          label: Text('Vincular a existente', style: TextStyle(color: cs.primary)),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
          ),
          onPressed: () => Navigator.pop(ctx, 'crear'),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Crear nuevo'),
        ),
      ],
    ),
  );
}
