import 'package:flutter/material.dart';

import 'impresora_preferencias.dart';

/// Tarjeta con los campos editables de cabecera de ticket, parámetros de papel
/// y acciones de guardado, prueba de impresión y previsualización.
class SeccionCabeceraImpresora extends StatelessWidget {
  /// Crea la sección de cabecera vinculada a [preferencias].
  const SeccionCabeceraImpresora({
    super.key,
    required this.preferencias,
    required this.onCambioPaperSize,
    required this.onGuardar,
    required this.onProbarImpresion,
    required this.onPreviewTicket,
  });

  final ImpresoraPreferencias preferencias;
  final ValueChanged<String> onCambioPaperSize;
  final VoidCallback onGuardar;
  final VoidCallback onProbarImpresion;
  final VoidCallback onPreviewTicket;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'CABECERA DEL TICKET',
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            _CampoTextoImpresora(
              controller: preferencias.nombre,
              label: 'Nombre de la Empresa',
              icon: Icons.business,
            ),
            const SizedBox(height: 12),
            _CampoTextoImpresora(
              controller: preferencias.ruc,
              label: 'RUC / Identificación',
              icon: Icons.badge_outlined,
            ),
            const SizedBox(height: 12),
            _CampoTextoImpresora(
              controller: preferencias.direccion,
              label: 'Dirección / Localidad',
              icon: Icons.location_on_outlined,
            ),
            const SizedBox(height: 12),
            _CampoTextoImpresora(
              controller: preferencias.telefono,
              label: 'Teléfono (ticket)',
              icon: Icons.phone_outlined,
            ),
            const SizedBox(height: 12),
            _CampoSerieBloqueado(controller: preferencias.serie),
            const SizedBox(height: 12),
            _SelectorAnchoPapel(
              valor: preferencias.selectedPaperSize,
              onChanged: onCambioPaperSize,
            ),
            const SizedBox(height: 12),
            _SelectorCodePage(valor: preferencias.selectedCodePage),
            const SizedBox(height: 20),
            _BotonesCabeceraImpresora(
              onGuardar: onGuardar,
              onProbarImpresion: onProbarImpresion,
              onPreviewTicket: onPreviewTicket,
            ),
          ],
        ),
      ),
    );
  }
}

class _CampoTextoImpresora extends StatelessWidget {
  const _CampoTextoImpresora({
    required this.controller,
    required this.label,
    required this.icon,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: cs.outline),
    );
    return TextField(
      controller: controller,
      style: TextStyle(color: cs.onSurface, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        prefixIcon: Icon(icon, color: cs.primary, size: 20),
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        border: borde,
        enabledBorder: borde,
      ),
    );
  }
}

class _CampoSerieBloqueado extends StatelessWidget {
  const _CampoSerieBloqueado({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      enabled: false,
      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
      decoration: InputDecoration(
        labelText: 'Serie boleta (automática por sistema)',
        helperText: 'Se maneja por correlativo del sistema y usuario.',
        helperStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
        labelStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
        prefixIcon: Icon(
          Icons.confirmation_num_outlined,
          color: cs.primary,
          size: 20,
        ),
        filled: true,
        fillColor: cs.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.outline),
        ),
      ),
    );
  }
}

class _SelectorAnchoPapel extends StatelessWidget {
  const _SelectorAnchoPapel({required this.valor, required this.onChanged});

  final String valor;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return DropdownButtonFormField<String>(
      initialValue: valor,
      decoration: _decoracionDropdown(
        cs,
        label: 'Ancho de papel',
        helper: 'Usa 80mm para PT-210, 58mm para modelos compactos',
      ),
      dropdownColor: cs.surface,
      items: ImpresoraPreferencias.paperSizes
          .map((sz) => DropdownMenuItem(value: sz, child: Text('$sz mm')))
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

class _SelectorCodePage extends StatelessWidget {
  const _SelectorCodePage({required this.valor});

  final String valor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return DropdownButtonFormField<String>(
      initialValue: valor,
      decoration: _decoracionDropdown(
        cs,
        label: 'Code page (caracteres)',
        helper: 'Fijado en CP1252 (estable para acentos)',
      ),
      dropdownColor: cs.surface,
      items: ImpresoraPreferencias.codePages
          .map((cp) => DropdownMenuItem(value: cp, child: Text(cp)))
          .toList(),
      onChanged: null,
    );
  }
}

InputDecoration _decoracionDropdown(
  ColorScheme cs, {
  required String label,
  required String helper,
}) {
  return InputDecoration(
    labelText: label,
    helperText: helper,
    labelStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
    filled: true,
    fillColor: cs.surfaceContainerHighest,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: cs.outline),
    ),
  );
}

class _BotonesCabeceraImpresora extends StatelessWidget {
  const _BotonesCabeceraImpresora({
    required this.onGuardar,
    required this.onProbarImpresion,
    required this.onPreviewTicket,
  });

  final VoidCallback onGuardar;
  final VoidCallback onProbarImpresion;
  final VoidCallback onPreviewTicket;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: onGuardar,
          icon: const Icon(Icons.save),
          label: const Text('GUARDAR CABECERA'),
          style: FilledButton.styleFrom(
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            minimumSize: const Size.fromHeight(48),
            shape: forma,
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onProbarImpresion,
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('IMPRIMIR PRUEBA'),
          style: OutlinedButton.styleFrom(
            foregroundColor: cs.primary,
            side: BorderSide(color: cs.primary),
            minimumSize: const Size.fromHeight(48),
            shape: forma,
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: onPreviewTicket,
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('Ver preview texto'),
          style: TextButton.styleFrom(
            foregroundColor: cs.primary,
            minimumSize: const Size.fromHeight(48),
            shape: forma,
          ),
        ),
      ],
    );
  }
}
