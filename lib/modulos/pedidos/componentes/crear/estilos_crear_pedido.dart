import 'package:flutter/material.dart';

/// Estilos y utilidades puras compartidas por el formulario de creación de pedidos.
class EstilosCrearPedido {
  const EstilosCrearPedido._();

  /// Construye la decoración estándar para campos de entrada del formulario.
  static InputDecoration campoDecoracion(
    BuildContext context,
    String label,
    IconData icon, {
    Widget? suffixIcon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: scheme.outline),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      prefixIcon: Icon(icon, color: scheme.primary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: borde,
      enabledBorder: borde,
    );
  }

  /// Combina una [fecha] y una [hora] en un único [DateTime].
  static DateTime combinarFechaHora(DateTime fecha, TimeOfDay hora) {
    return DateTime(
      fecha.year,
      fecha.month,
      fecha.day,
      hora.hour,
      hora.minute,
    );
  }

  /// Parsea una cadena en formato `HH:mm` a [TimeOfDay], o retorna `null` si es inválida.
  static TimeOfDay? parsearHoraTexto(String valor) {
    final parts = valor.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    if (h < 0 || h >= 24 || m < 0 || m >= 60) return null;
    return TimeOfDay(hour: h, minute: m);
  }
}
