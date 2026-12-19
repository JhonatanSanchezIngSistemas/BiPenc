import 'package:flutter/material.dart';
import 'package:bipenc/datos/modelos/venta.dart';
import 'package:bipenc/modulos/caja/proveedor_caja.dart';
import 'package:bipenc/servicios/servicio_configuracion.dart';
import 'package:bipenc/servicios/servicio_despacho.dart';
import 'package:bipenc/servicios/servicio_impresion.dart';
import 'package:bipenc/servicios/servicio_pdf.dart';
import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:bipenc/utilidades/registro_app.dart';

/// Ejecuta el flujo post-venta (aviso de aprobación, impresión/PDF, picking y limpieza).
Future<void> ejecutarFlujoPostVenta(
  BuildContext context, {
  required Venta venta,
  required ProveedorCaja pos,
  required VoidCallback onSalirModoRafaga,
}) async {
  try {
    if (venta.estadoSunat == 'pendiente_aprobacion') {
      await _mostrarDialogoPendienteAprobacion(context, venta);
      if (!context.mounted) return;
      await ServicioDespacho().preguntarYAbrirPicking(context, venta);
      pos.finalizarVentaYLimpiar();
      onSalirModoRafaga();
      return;
    }

    final accion = await _mostrarDialogoComprobante(context, venta);
    if (!context.mounted) return;

    final turnoEstado = pos.cajaOmitida ? 'Inventario' : 'Abierto';
    if (accion == 'thermal') {
      await _imprimirTermica(context, venta, turnoEstado);
    } else if (accion == 'pdf') {
      await _generarYCompartirPdf(context, venta);
    }

    if (!context.mounted) return;
    await ServicioDespacho().preguntarYAbrirPicking(context, venta);
    pos.finalizarVentaYLimpiar();
    onSalirModoRafaga();
  } catch (e, st) {
    RegistroApp.error('Error post-venta en UI', tag: 'POS', error: e, stackTrace: st);
  }
}

Future<String?> _mostrarDialogoComprobante(BuildContext context, Venta venta) {
  final cs = Theme.of(context).colorScheme;
  final mensaje = _construirMensajePostVenta(venta);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(borderRadius: TokensRadio.lg),
      title: Row(
        children: [
          Icon(
            venta.synced ? Icons.check_circle_rounded : Icons.cloud_off_rounded,
            color: venta.synced ? TokensColor.exito : TokensColor.advertencia,
          ),
          const SizedBox(width: TokensEspacio.sm),
          Text(
            venta.synced ? 'Venta Guardada' : 'Guardado Offline',
            style: TokensTipografia.titulo.copyWith(color: cs.onSurface),
          ),
        ],
      ),
      content: Text(
        mensaje,
        style: TokensTipografia.cuerpoSecundario.copyWith(
          color: cs.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      actions: _buildAccionesPostVenta(ctx, cs),
    ),
  );
}

String _construirMensajePostVenta(Venta venta) {
  final estado = venta.synced
      ? 'Sincronizado con servidor\n'
      : 'Guardado localmente (sin internet)\nSincronizará automáticamente cuando haya conexión\n';
  return 'Total: S/.${venta.total.toStringAsFixed(2)}\n\n'
      '$estado¿Imprimir comprobante ahora?';
}

List<Widget> _buildAccionesPostVenta(BuildContext ctx, ColorScheme cs) {
  return [
    TextButton(
      onPressed: () {
        RegistroApp.info('Botón Omitir post-venta', tag: 'UX_ACCION');
        Navigator.pop(ctx, 'skip');
      },
      child: Text('OMITIR', style: TextStyle(color: cs.onSurfaceVariant)),
    ),
    FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: cs.surfaceContainerHighest,
        foregroundColor: cs.onSurface,
      ),
      onPressed: () {
        RegistroApp.info('Botón PDF post-venta', tag: 'UX_ACCION');
        Navigator.pop(ctx, 'pdf');
      },
      icon: const Icon(Icons.picture_as_pdf, size: 18),
      label: const Text('PDF'),
    ),
    FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
      ),
      onPressed: () {
        RegistroApp.info('Botón Imprimir post-venta', tag: 'UX_ACCION');
        Navigator.pop(ctx, 'thermal');
      },
      icon: const Icon(Icons.print, size: 18),
      label: const Text('IMPRIMIR'),
    ),
  ];
}

Future<void> _imprimirTermica(
  BuildContext context,
  Venta venta,
  String turnoEstado,
) async {
  final impreso = await ServicioImpresion().imprimirComprobante(
    venta,
    turnoEstado: turnoEstado,
  );
  if (impreso || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Row(
        children: [
          Icon(Icons.print_disabled, color: Colors.white),
          SizedBox(width: 8),
          Expanded(child: Text('Impresora no conectada. La venta fue guardada.')),
        ],
      ),
      backgroundColor: TokensColor.advertencia,
      duration: Duration(seconds: 4),
    ),
  );
}

Future<void> _generarYCompartirPdf(BuildContext context, Venta venta) async {
  try {
    final tasa = await ServicioConfiguracion.obtenerIGVActual();
    final vendedorAlias = await ServicioImpresion.obtenerAliasVendedor();
    final pdf = await ServicioPdf.generateVentaPdf(
      items: venta.items,
      total: venta.total,
      vendedor: vendedorAlias,
      correlativo: venta.id,
      cliente: venta.nombreCliente,
      dniRuc: venta.documentoCliente,
      tipo: venta.tipoComprobante == TipoComprobante.factura
          ? 'FACTURA ELECTRÓNICA'
          : 'BOLETA ELECTRÓNICA',
      metodoPago: venta.metodoPago.name,
      montoRecibido: venta.montoRecibido,
      vuelto: venta.vuelto,
      tasaIgv: tasa,
      subtotalSinIgv: venta.operacionGravada,
      igvValue: venta.igv,
    );
    await ServicioPdf.shareVentaPdf(pdf);
  } catch (e, st) {
    RegistroApp.warn('No se pudo generar PDF post-venta', tag: 'POS', error: e, stackTrace: st);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('No se pudo generar PDF: $e'),
        backgroundColor: TokensColor.error,
      ),
    );
  }
}

Future<void> _mostrarDialogoPendienteAprobacion(
  BuildContext context,
  Venta venta,
) async {
  RegistroApp.info(
    'Aviso venta pendiente aprobación: ${venta.correlativo ?? venta.id}',
    tag: 'UX_ACCION',
  );
  final cs = Theme.of(context).colorScheme;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(borderRadius: TokensRadio.lg),
      title: Row(
        children: [
          Icon(Icons.hourglass_top_rounded, color: cs.primary, size: 22),
          const SizedBox(width: TokensEspacio.sm),
          Expanded(
            child: Text(
              'Pendiente de aprobación',
              style: TokensTipografia.titulo.copyWith(color: cs.onSurface),
            ),
          ),
        ],
      ),
      content: Text(
        'Total: S/ ${venta.total.toStringAsFixed(2)}\n\n'
        'Venta registrada y enviada para aprobación del Administrador. '
        'El comprobante fiscal se habilitará cuando sea aprobado en Tablero Admin.',
        style: TokensTipografia.cuerpoSecundario.copyWith(
          color: cs.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
          ),
          onPressed: () {
            RegistroApp.info('Botón Entendido pendiente aprobación', tag: 'UX_ACCION');
            Navigator.pop(ctx);
          },
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}
