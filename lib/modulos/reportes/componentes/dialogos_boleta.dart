import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';

import '../../../servicios/sunat/servicio_sunat.dart';

/// Diálogos y hojas modales reutilizables del módulo de boletas.
abstract final class DialogosBoleta {
  /// Muestra el texto monoespaciado de vista previa de un ticket con formato papel.
  static Future<void> mostrarPreviewTicket(
    BuildContext context,
    String text,
  ) {
    return showDialog<void>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
          title: Row(
            children: [
              Icon(Icons.receipt_long_outlined, size: 20, color: cs.primary),
              const SizedBox(width: 8),
              Text('Vista previa de ticket',
                  style: TextStyle(color: cs.onSurface, fontSize: 17)),
            ],
          ),
          content: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.outline.withValues(alpha: 0.3)),
            ),
            child: SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SelectableText(
                  text,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    height: 1.35,
                    color: cs.onSurface,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
          ],
        );
      },
    );
  }

  /// Abre el selector modal de formato PDF (`'a4'` o `'58'`).
  static Future<String?> mostrarOpcionesPdf(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('PDF A4 (impresora normal)'),
              onTap: () => Navigator.pop(ctx, 'a4'),
            ),
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('PDF ticket 58mm'),
              onTap: () => Navigator.pop(ctx, '58'),
            ),
          ],
        ),
      ),
    );
  }

  /// Solicita confirmación antes de reabrir una Nota de Venta en Caja.
  static Future<bool> mostrarConfirmacionEdicionNv(
    BuildContext context, {
    required String correlativo,
    required dynamic rawId,
  }) async {
    final etiqueta = correlativo.isNotEmpty ? correlativo : 'Ticket #$rawId';
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar en Caja'),
        content: Text(
          'Los productos de $etiqueta se cargarán en Caja para editar y la nota anterior quedará anulada. ¿Continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    return res == true;
  }

  /// Solicita el motivo de anulación y si debe enviarse Comunicación de Baja (RA).
  static Future<({String motivo, bool enviarBajaSunat})?> mostrarAnulacion(
    BuildContext context, {
    required String correlativo,
    required bool puedeComunicarBaja,
  }) {
    return showDialog<({String motivo, bool enviarBajaSunat})>(
      context: context,
      builder: (_) => _DialogoAnulacionBoleta(
        correlativo: correlativo,
        puedeComunicarBaja: puedeComunicarBaja,
      ),
    );
  }

  /// Muestra el resultado devuelto por SUNAT tras comunicar una baja oficial (RA).
  static Future<void> mostrarResultadoBajaSunat(
    BuildContext context, {
    required String correlativo,
    required ResultadoBajaSunat resultado,
  }) {
    final estadoUpper = resultado.estadoSunat.toUpperCase();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = resultado.estadoSunat == 'aceptado'
        ? TokensColor.exitoTextoPara(isDark)
        : TokensColor.advertenciaTextoPara(isDark);
    final descripcion = resultado.descripcion?.trim() ?? '';

    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Comunicación de Baja SUNAT'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Comprobante: $correlativo'),
            const SizedBox(height: 6),
            Text(
              'Identificador RA: ${resultado.identificadorRa ?? '-'}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            SelectableText('Ticket SUNAT: ${resultado.ticket ?? '-'}'),
            const SizedBox(height: 6),
            Text(
              'Estado: $estadoUpper',
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
            if (descripcion.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(descripcion),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }
}

class _DialogoAnulacionBoleta extends StatefulWidget {
  final String correlativo;
  final bool puedeComunicarBaja;

  const _DialogoAnulacionBoleta({
    required this.correlativo,
    required this.puedeComunicarBaja,
  });

  @override
  State<_DialogoAnulacionBoleta> createState() =>
      _DialogoAnulacionBoletaState();
}

class _DialogoAnulacionBoletaState extends State<_DialogoAnulacionBoleta> {
  final TextEditingController _motivoCtrl = TextEditingController();
  late bool _enviarBaja = widget.puedeComunicarBaja;

  @override
  void dispose() {
    _motivoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.puedeComunicarBaja
            ? 'Anular Factura (${widget.correlativo})'
            : 'Anular boleta',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _motivoCtrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Motivo de anulación',
              helperText:
                  _enviarBaja ? 'Mínimo 5 caracteres para SUNAT (RA)' : null,
              border: const OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          if (widget.puedeComunicarBaja) ...[
            const SizedBox(height: 10),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _enviarBaja,
              onChanged: (v) => setState(() => _enviarBaja = v ?? true),
              title: const Text(
                'Comunicar Baja oficial a SUNAT (RA)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Envía Comunicación de Baja (RA) y registra el ticket SUNAT.',
                style: TextStyle(fontSize: 11.5),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            (motivo: _motivoCtrl.text.trim(), enviarBajaSunat: _enviarBaja),
          ),
          child: Text(_enviarBaja ? 'Enviar Baja RA' : 'Anular'),
        ),
      ],
    );
  }
}
