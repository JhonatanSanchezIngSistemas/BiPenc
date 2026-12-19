import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'resumen_carrito.dart';

/// Vista dividida de escaneo continuo (modo ráfaga) con carrito en tiempo real.
class VistaRafagaCaja extends StatelessWidget {
  /// Proveedor de estado de caja.
  final ProveedorCaja pos;

  /// Controlador activo del escáner de cámara.
  final MobileScannerController controller;

  /// Callback al detectar un código de barras en la cámara.
  final void Function(BarcodeCapture capture) onDetect;

  /// Callback para cerrar el modo ráfaga.
  final VoidCallback onCerrarRafaga;

  /// Callback para disparar escaneo simple desde el resumen.
  final Future<void> Function() onScanProduct;

  /// Callback para abrir el diálogo de producto rápido.
  final VoidCallback onAgregarProductoRapido;

  /// Callback para salir de ráfaga y abrir la búsqueda manual.
  final VoidCallback onAbrirBusqueda;

  /// Crea la vista del modo ráfaga para [pos].
  const VistaRafagaCaja({
    super.key,
    required this.pos,
    required this.controller,
    required this.onDetect,
    required this.onCerrarRafaga,
    required this.onScanProduct,
    required this.onAgregarProductoRapido,
    required this.onAbrirBusqueda,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            flex: 4,
            child: Stack(
              children: [
                MobileScanner(controller: controller, onDetect: onDetect),
                Positioned(
                  top: 12,
                  right: 12,
                  child: FloatingActionButton(
                    mini: true,
                    backgroundColor: TokensColor.error,
                    foregroundColor: Colors.white,
                    heroTag: 'closeRafaga',
                    onPressed: onCerrarRafaga,
                    child: const Icon(Icons.close),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 6,
            child: Container(
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border(top: BorderSide(color: cs.outline, width: 1)),
              ),
              child: ResumenCarrito(
                pos: pos,
                onScanProduct: onScanProduct,
                onAgregarProductoRapido: onAgregarProductoRapido,
                onAbrirBusqueda: onAbrirBusqueda,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
