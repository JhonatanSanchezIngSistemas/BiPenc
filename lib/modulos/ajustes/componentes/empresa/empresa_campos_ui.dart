import 'dart:io';

import 'package:flutter/material.dart';

import 'empresa_controladores.dart';

/// Construye la decoración estándar de campos para configuración de empresa.
InputDecoration decoracionCampoEmpresa(
  BuildContext context, {
  required IconData icon,
  Widget? suffixIcon,
  String? helper,
}) {
  final cs = Theme.of(context).colorScheme;
  return InputDecoration(
    prefixIcon: Icon(icon, color: cs.primary.withValues(alpha: 0.7), size: 20),
    suffixIcon: suffixIcon,
    helperText: helper,
    helperStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 10),
    filled: true,
    fillColor: cs.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: _bordeCampo(cs.outline),
    enabledBorder: _bordeCampo(cs.outline),
    focusedBorder: _bordeCampo(cs.primary, width: 1.5),
    errorStyle: TextStyle(color: cs.error, fontSize: 10),
  );
}

OutlineInputBorder _bordeCampo(Color color, {double width = 1.0}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );
}

/// Encabezado tipográfico de una sección dentro del formulario de empresa.
class TituloSeccionEmpresa extends StatelessWidget {
  /// Crea el título estilizado de sección.
  const TituloSeccionEmpresa({super.key, required this.titulo});

  /// Texto de la sección mostrado en mayúsculas.
  final String titulo;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      titulo,
      style: TextStyle(
        color: cs.primary,
        fontWeight: FontWeight.w900,
        fontSize: 10,
        letterSpacing: 2.2,
      ),
    );
  }
}

/// Campo de texto etiquetado con el diseño del módulo de empresa.
class CampoTextoEmpresa extends StatelessWidget {
  /// Crea un campo de formulario con etiqueta superior e ícono prefijo.
  const CampoTextoEmpresa({
    super.key,
    required this.label,
    required this.controller,
    required this.icon,
    this.keyboardType,
    this.validator,
    this.helper,
    this.suffixIcon,
    this.maxLines = 1,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final IconData icon;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final String? helper;
  final Widget? suffixIcon;
  final int maxLines;
  final void Function(String)? onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _EtiquetaCampoEmpresa(texto: label.toUpperCase()),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
            onChanged: onChanged,
            maxLines: maxLines,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            decoration: decoracionCampoEmpresa(
              context,
              icon: icon,
              suffixIcon: suffixIcon,
              helper: helper,
            ),
          ),
        ],
      ),
    );
  }
}

class _EtiquetaCampoEmpresa extends StatelessWidget {
  const _EtiquetaCampoEmpresa({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        texto,
        style: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 9,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

/// Selector visual del archivo de logo corporativo.
class SeccionLogoEmpresa extends StatelessWidget {
  /// Crea la fila de vista previa y carga del logo.
  const SeccionLogoEmpresa({
    super.key,
    required this.logoFile,
    required this.onSeleccionarLogo,
  });

  final File? logoFile;
  final VoidCallback onSeleccionarLogo;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: cs.primaryContainer,
          backgroundImage: logoFile != null ? FileImage(logoFile!) : null,
          child: logoFile == null
              ? Icon(
                  Icons.business_center_outlined,
                  size: 34,
                  color: cs.primary,
                )
              : null,
        ),
        const SizedBox(width: 16),
        OutlinedButton.icon(
          onPressed: onSeleccionarLogo,
          icon: const Icon(Icons.upload_file_outlined, size: 18),
          label: const Text('Seleccionar logo'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: cs.primary,
            side: BorderSide(color: cs.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }
}

/// Selector desplegable de moneda fiscal (`PEN` o `USD`).
class SelectorMonedaEmpresa extends StatelessWidget {
  /// Crea el desplegable de moneda sincronizado con [onChanged].
  const SelectorMonedaEmpresa({
    super.key,
    required this.moneda,
    required this.onChanged,
  });

  final String moneda;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _EtiquetaCampoEmpresa(texto: 'MONEDA'),
          DropdownButtonFormField<String>(
            initialValue: moneda,
            dropdownColor: cs.surface,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            decoration: decoracionCampoEmpresa(
              context,
              icon: Icons.payments_outlined,
            ),
            items: EmpresaControladores.monedas
                .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                .toList(),
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ],
      ),
    );
  }
}

/// Botón principal para guardar y sincronizar la configuración de empresa.
class BotonGuardarEmpresa extends StatelessWidget {
  /// Crea el botón con estado de guardado activo.
  const BotonGuardarEmpresa({
    super.key,
    required this.guardando,
    required this.onPressed,
  });

  final bool guardando;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: guardando ? null : onPressed,
        icon: Icon(Icons.save_as_outlined, color: cs.onPrimary),
        label: Text(
          guardando ? 'GUARDANDO...' : 'GUARDAR Y SINCRONIZAR',
          style: TextStyle(
            color: cs.onPrimary,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
