import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

import '../../../utilidades/registro_app.dart';

/// Fila de acciones primarias y menú contextual de un comprobante.
class AccionesBoleta extends StatelessWidget {
  /// Indica si el comprobante se encuentra anulado.
  final bool anulada;

  /// Indica si el comprobante es electrónico (serie B o F).
  final bool esComprobanteSunat;

  /// Indica si el comprobante es una Nota de Venta interna (serie NV).
  final bool esNotaVenta;

  /// Indica si el comprobante ya fue aceptado por SUNAT.
  final bool sunatAceptado;

  /// Indica si espera aprobación del administrador antes de emitir e imprimir.
  final bool pendienteAprobacion;

  /// Acción para abrir la vista previa del ticket.
  final VoidCallback onPreview;

  /// Acción para reimprimir el comprobante.
  final VoidCallback onReimprimir;

  /// Acción para abrir las opciones de exportación PDF.
  final VoidCallback onPdf;

  /// Acción para enviar o verificar el comprobante en SUNAT.
  final VoidCallback onSunat;

  /// Acción para anular o comunicar baja SUNAT (RA).
  final VoidCallback onAnular;

  /// Acción opcional para reabrir una Nota de Venta en Caja.
  final VoidCallback? onEditarEnCaja;

  /// Crea el bloque de acciones para una tarjeta de boleta.
  const AccionesBoleta({
    super.key,
    required this.anulada,
    required this.esComprobanteSunat,
    this.esNotaVenta = false,
    required this.sunatAceptado,
    this.pendienteAprobacion = false,
    required this.onPreview,
    required this.onReimprimir,
    required this.onPdf,
    required this.onSunat,
    required this.onAnular,
    this.onEditarEnCaja,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final errorColor = isDark ? const Color(0xFFF87171) : TokensColor.error;
    final sunatColor = sunatAceptado
        ? (isDark ? const Color(0xFF4ADE80) : TokensColor.exito)
        : (isDark ? const Color(0xFFFBBF24) : TokensColor.advertencia);
    final bloquearImpresion = anulada || pendienteAprobacion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pendienteAprobacion && !anulada)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Esperando aprobación del Administrador antes de emitir e imprimir.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: _BotonAccionPrimaria(
                icono: Icons.print_outlined,
                etiqueta: 'Imprimir',
                onPressed: bloquearImpresion
                    ? null
                    : () {
                        RegistroApp.info(
                          'Botón Imprimir boleta',
                          tag: 'UX_ACCION',
                        );
                        onReimprimir();
                      },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BotonAccionPrimaria(
                icono: Icons.picture_as_pdf_outlined,
                etiqueta: 'PDF',
                onPressed: bloquearImpresion
                    ? null
                    : () {
                        RegistroApp.info('Botón PDF boleta', tag: 'UX_ACCION');
                        onPdf();
                      },
              ),
            ),
            const SizedBox(width: 8),
            _MenuMasAcciones(
              anulada: anulada,
              esComprobanteSunat: esComprobanteSunat,
              esNotaVenta: esNotaVenta,
              sunatAceptado: sunatAceptado,
              sunatColor: sunatColor,
              errorColor: errorColor,
              onSelected: _manejarSeleccion,
            ),
          ],
        ),
      ],
    );
  }

  void _manejarSeleccion(String value) {
    switch (value) {
      case 'preview':
        onPreview();
      case 'editar_caja':
        onEditarEnCaja?.call();
      case 'sunat':
        RegistroApp.info('Botón Enviar a SUNAT', tag: 'UX_ACCION');
        onSunat();
      case 'anular':
        RegistroApp.info('Botón Anular / Baja SUNAT', tag: 'UX_ACCION');
        onAnular();
    }
  }
}

class _BotonAccionPrimaria extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final VoidCallback? onPressed;

  const _BotonAccionPrimaria({
    required this.icono,
    required this.etiqueta,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      icon: Icon(icono, size: 18),
      label: Text(etiqueta),
    );
  }
}

class _MenuMasAcciones extends StatelessWidget {
  final bool anulada;
  final bool esComprobanteSunat;
  final bool esNotaVenta;
  final bool sunatAceptado;
  final Color sunatColor;
  final Color errorColor;
  final ValueChanged<String> onSelected;

  const _MenuMasAcciones({
    required this.anulada,
    required this.esComprobanteSunat,
    required this.esNotaVenta,
    required this.sunatAceptado,
    required this.sunatColor,
    required this.errorColor,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: 'Más acciones',
      onSelected: onSelected,
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'preview',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.visibility_outlined),
            title: Text('Vista previa'),
          ),
        ),
        if (!anulada && esNotaVenta)
          const PopupMenuItem(
            value: 'editar_caja',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.edit_note_outlined),
              title: Text('Editar en Caja'),
            ),
          ),
        if (!anulada && esComprobanteSunat)
          PopupMenuItem(
            value: 'sunat',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                sunatAceptado
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_upload_outlined,
                color: sunatColor,
              ),
              title: Text(
                sunatAceptado ? 'Verificar en SUNAT' : 'Enviar a SUNAT',
              ),
            ),
          ),
        if (!anulada)
          PopupMenuItem(
            value: 'anular',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.block_outlined, color: errorColor),
              title: Text(
                'Anular / Baja SUNAT',
                style: TextStyle(color: errorColor),
              ),
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Icon(Icons.more_horiz, color: cs.onSurfaceVariant),
      ),
    );
  }
}
