import 'package:bipenc/ui/diseno/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../servicios/sunat/servicio_sunat.dart';

enum AccionReaperturaComprobante { copiar, anularYReabrir, cancelar }

/// Diálogos y hojas modales reutilizables del módulo de boletas.
abstract final class DialogosBoleta {
  /// Presenta solo las acciones legalmente disponibles para el comprobante.
  static Future<AccionReaperturaComprobante> mostrarOpcionesReapertura(
    BuildContext context, {
    required String correlativo,
    required bool esNotaVenta,
    required bool aceptadoSunat,
  }) async {
    final res = await showDialog<AccionReaperturaComprobante>(
      context: context,
      builder: (ctx) => _DialogoReapertura(
        correlativo: correlativo,
        esNotaVenta: esNotaVenta,
        aceptadoSunat: aceptadoSunat,
      ),
    );
    return res ?? AccionReaperturaComprobante.cancelar;
  }

  /// Resume el resultado tributario y los datos del documento escaneado.
  static Future<bool> mostrarValidacionComprobante(
    BuildContext context, {
    required Map<String, dynamic> row,
    required String estadoSunat,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => _DialogoValidacionComprobante(
        row: row,
        estadoSunat: estadoSunat,
      ),
    );
    return res ?? false;
  }

  /// Muestra el texto monoespaciado de vista previa de un ticket con formato papel térmico.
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
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
          title: Row(
            children: [
              Icon(Icons.receipt_long_outlined, size: 20, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Vista previa de ticket',
                    style: TextStyle(color: cs.onSurface, fontSize: 17)),
              ),
            ],
          ),
          content: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SelectableText(
                  text,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    height: 1.35,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: text));
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                      content: Text('Ticket copiado al portapapeles')),
                );
              },
              icon: const Icon(Icons.copy_outlined, size: 18),
              label: const Text('Copiar'),
            ),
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

class _DialogoReapertura extends StatelessWidget {
  const _DialogoReapertura({
    required this.correlativo,
    required this.esNotaVenta,
    required this.aceptadoSunat,
  });

  final String correlativo;
  final bool esNotaVenta;
  final bool aceptadoSunat;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Reabrir en Caja'),
        content: Text(_mensaje),
        actions: _acciones(context),
      );

  String get _mensaje {
    if (aceptadoSunat) {
      return '$correlativo ya fue aceptado por SUNAT. Se conserva sin cambios; '
          'para corregirlo use Baja SUNAT (RA/RC) o Nota de Crédito (07).';
    }
    return 'Elija si desea copiar sus productos a Caja o anular la versión '
        'anterior antes de reabrir.';
  }

  List<Widget> _acciones(BuildContext context) {
    final options = <Widget>[
      TextButton(
        onPressed: () =>
            Navigator.pop(context, AccionReaperturaComprobante.cancelar),
        child: const Text('Cancelar'),
      ),
      FilledButton.tonal(
        onPressed: () =>
            Navigator.pop(context, AccionReaperturaComprobante.copiar),
        child: const Text('Solo copiar a Caja'),
      ),
    ];
    if (esNotaVenta || !aceptadoSunat) options.add(_botonAnular(context));
    return options;
  }

  Widget _botonAnular(BuildContext context) => FilledButton(
        onPressed: () => Navigator.pop(
          context,
          AccionReaperturaComprobante.anularYReabrir,
        ),
        child: const Text('Anular anterior y reabrir'),
      );
}

class _DialogoValidacionComprobante extends StatelessWidget {
  const _DialogoValidacionComprobante({
    required this.row,
    required this.estadoSunat,
  });

  final Map<String, dynamic> row;
  final String estadoSunat;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Validación de comprobante'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _detalles(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cerrar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Vista previa'),
          ),
        ],
      );

  List<Widget> _detalles() {
    final corr = (row['correlativo'] ?? '').toString();
    return [
      _estado(corr),
      _dato('Comprobante', corr),
      _dato('RUC / DNI', _valor('documento_cliente')),
      _dato('Monto', 'S/ ${_valor('total')}'),
      _dato('Atendió', _resolverVendedor()),
    ];
  }

  String _resolverVendedor() {
    final nombre = _valor('emisor_nombre_completo');
    return nombre == 'No registrado' ? _valor('alias_vendedor') : nombre;
  }

  Widget _estado(String corr) {
    final rawAnulada = row['anulado'];
    final anulada = rawAnulada == true ||
        rawAnulada == 1 ||
        rawAnulada?.toString().toLowerCase() == 'true';
    final esNv = corr.toUpperCase().startsWith('NV');
    final valido = estadoSunat.toLowerCase() == 'aceptado';
    final label = anulada
        ? 'ANULADO'
        : esNv
            ? 'CONTROL INTERNO'
            : valido
                ? 'VÁLIDO · ACEPTADO SUNAT'
                : 'PENDIENTE SUNAT';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }

  String _valor(String key, {String? alternativa}) {
    final value = (row[key] ?? (alternativa == null ? null : row[alternativa]))
        ?.toString()
        .trim();
    return value == null || value.isEmpty ? 'No registrado' : value;
  }

  Widget _dato(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 4), child: Text('$label: $value'));
}
